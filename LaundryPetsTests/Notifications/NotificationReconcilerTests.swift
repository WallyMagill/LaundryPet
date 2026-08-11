import Foundation
import Testing
@testable import LaundryPets

struct NotificationReconcilerTests {
    @Test("Reconciliation preserves matching requests and replaces changed requests")
    func planDiffSchedulesOnlyMissingAndChanged() async throws {
        let unchanged = makeNotification(index: 0, revision: 1)
        let changed = makeNotification(index: 1, revision: 2)
        let missing = makeNotification(index: 2, revision: 1)
        let staleIdentifier = "\(LaundryNotificationIdentifier.appOwnedPrefix)stale"
        let foreignIdentifier = "another.app.notification"
        let client = RecordingNotificationClient(
            authorization: .authorized,
            pending: [
                PendingNotificationRequest(
                    identifier: unchanged.identifier,
                    signature: unchanged.signature
                ),
                PendingNotificationRequest(
                    identifier: changed.identifier,
                    signature: "old-signature"
                ),
                PendingNotificationRequest(identifier: staleIdentifier, signature: "stale"),
                PendingNotificationRequest(identifier: foreignIdentifier, signature: "foreign")
            ]
        )
        let reconciler = NotificationReconciler(client: client)

        let result = try await reconciler.reconcile(
            plan: NotificationPlan(notifications: [unchanged, changed, missing]),
            appNotificationsEnabled: true
        )
        let state = await client.recordedState()

        #expect(result.disposition == NotificationReconciliationDisposition.applied)
        #expect(result.removedIdentifiers == [staleIdentifier])
        #expect(Set(result.scheduledIdentifiers) == Set([changed.identifier, missing.identifier]))
        #expect(result.unchangedIdentifiers == [unchanged.identifier])
        #expect(
            Set(state.scheduled.map { $0.identifier })
                == Set([changed.identifier, missing.identifier])
        )
        #expect(state.pending.contains { $0.identifier == foreignIdentifier })
        #expect(state.categoryRegistrationCount == 1)
    }

    @Test("An app-level disabled preference clears only Laundry Pets requests")
    func disabledPreferenceClearsOwnedRequests() async throws {
        let owned = makeNotification(index: 0, revision: 1)
        let foreign = PendingNotificationRequest(identifier: "another.app", signature: nil)
        let client = RecordingNotificationClient(
            authorization: .authorized,
            pending: [
                PendingNotificationRequest(identifier: owned.identifier, signature: owned.signature),
                foreign
            ]
        )

        let result = try await NotificationReconciler(client: client).reconcile(
            plan: NotificationPlan(notifications: [owned]),
            appNotificationsEnabled: false
        )
        let state = await client.recordedState()

        #expect(
            result.disposition
                == NotificationReconciliationDisposition.disabledByPreference
        )
        #expect(result.removedIdentifiers == [owned.identifier])
        #expect(state.scheduled.isEmpty)
        #expect(state.pending == [foreign])
    }

    @Test("Denied authorization clears stale owned requests and schedules nothing")
    func deniedAuthorizationClearsOwnedRequests() async throws {
        let owned = makeNotification(index: 0, revision: 1)
        let client = RecordingNotificationClient(
            authorization: NotificationAuthorizationSnapshot(
                status: .denied,
                alertsEnabled: false,
                soundsEnabled: false,
                badgesEnabled: false
            ),
            pending: [
                PendingNotificationRequest(identifier: owned.identifier, signature: owned.signature)
            ]
        )

        let result = try await NotificationReconciler(client: client).reconcile(
            plan: NotificationPlan(notifications: [owned]),
            appNotificationsEnabled: true
        )
        let state = await client.recordedState()

        #expect(
            result.disposition
                == NotificationReconciliationDisposition.authorizationDenied
        )
        #expect(result.removedIdentifiers == [owned.identifier])
        #expect(state.scheduled.isEmpty)
        #expect(state.pending.isEmpty)
    }

    @Test("Applying the same plan twice is idempotent")
    func idempotentReconciliation() async throws {
        let notification = makeNotification(index: 0, revision: 1)
        let client = RecordingNotificationClient(authorization: .authorized)
        let reconciler = NotificationReconciler(client: client)
        let plan = NotificationPlan(notifications: [notification])

        _ = try await reconciler.reconcile(plan: plan, appNotificationsEnabled: true)
        let second = try await reconciler.reconcile(plan: plan, appNotificationsEnabled: true)
        let state = await client.recordedState()

        #expect(second.scheduledIdentifiers.isEmpty)
        #expect(second.removedIdentifiers.isEmpty)
        #expect(second.unchangedIdentifiers == [notification.identifier])
        #expect(state.scheduled.count == 1)
    }

    @Test("Reconciliation frees only required capacity before additions")
    func removesOnlyRequiredStaleRequestsBeforeAdding() async throws {
        let changed = makeNotification(index: 0, revision: 2)
        let addition = makeNotification(index: 1, revision: 1)
        let firstStale = "\(LaundryNotificationIdentifier.appOwnedPrefix)stale.a"
        let secondStale = "\(LaundryNotificationIdentifier.appOwnedPrefix)stale.b"
        let foreign = (0..<61).map {
            PendingNotificationRequest(identifier: "foreign.\($0)", signature: nil)
        }
        let client = RecordingNotificationClient(
            authorization: .authorized,
            pending: foreign + [
                PendingNotificationRequest(identifier: changed.identifier, signature: "old"),
                PendingNotificationRequest(identifier: firstStale, signature: nil),
                PendingNotificationRequest(identifier: secondStale, signature: nil)
            ]
        )

        let result = try await NotificationReconciler(client: client).reconcile(
            plan: NotificationPlan(notifications: [changed, addition]),
            appNotificationsEnabled: true
        )
        let state = await client.recordedState()

        #expect(state.removed == [[firstStale], [secondStale]])
        #expect(state.scheduled.map(\.identifier) == [changed.identifier, addition.identifier])
        #expect(state.maximumPendingCount == NotificationReconciler.maximumPendingRequests)
        #expect(result.deferredIdentifiers.isEmpty)
    }

    @Test("A schedule failure preserves stale reminders when capacity is available")
    func scheduleFailurePreservesStaleRequests() async {
        let stale = "\(LaundryNotificationIdentifier.appOwnedPrefix)stale"
        let client = RecordingNotificationClient(
            authorization: .authorized,
            pending: [PendingNotificationRequest(identifier: stale, signature: nil)],
            scheduleFailureAtAttempt: 0
        )

        do {
            _ = try await NotificationReconciler(client: client).reconcile(
                plan: NotificationPlan(notifications: [makeNotification(index: 0, revision: 1)]),
                appNotificationsEnabled: true
            )
            Issue.record("Expected scheduling to fail")
        } catch RecordingNotificationClientError.scheduleFailed {
            // Expected.
        } catch {
            Issue.record("Unexpected error: \(error)")
        }

        let state = await client.recordedState()
        #expect(state.removed.isEmpty)
        #expect(state.pending == [PendingNotificationRequest(identifier: stale, signature: nil)])
    }

    @Test("A full-queue failure removes only the single stale request needed for capacity")
    func fullQueueFailureLimitsPreRemoval() async {
        let firstStale = "\(LaundryNotificationIdentifier.appOwnedPrefix)stale.a"
        let secondStale = "\(LaundryNotificationIdentifier.appOwnedPrefix)stale.b"
        let foreign = (0..<62).map {
            PendingNotificationRequest(identifier: "foreign.\($0)", signature: nil)
        }
        let client = RecordingNotificationClient(
            authorization: .authorized,
            pending: foreign + [
                PendingNotificationRequest(identifier: firstStale, signature: nil),
                PendingNotificationRequest(identifier: secondStale, signature: nil)
            ],
            scheduleFailureAtAttempt: 0
        )

        do {
            _ = try await NotificationReconciler(client: client).reconcile(
                plan: NotificationPlan(notifications: [makeNotification(index: 0, revision: 1)]),
                appNotificationsEnabled: true
            )
            Issue.record("Expected scheduling to fail")
        } catch RecordingNotificationClientError.scheduleFailed {
            // Expected.
        } catch {
            Issue.record("Unexpected error: \(error)")
        }

        let state = await client.recordedState()
        #expect(state.removed == [[firstStale]])
        #expect(state.pending.contains { $0.identifier == secondStale })
        #expect(state.pending.count == NotificationReconciler.maximumPendingRequests - 1)
    }

    @Test("A full queue defers additions rather than exceeding the system limit")
    func fullQueueDefersAdditions() async throws {
        let foreign = (0..<NotificationReconciler.maximumPendingRequests).map {
            PendingNotificationRequest(identifier: "foreign.\($0)", signature: nil)
        }
        let client = RecordingNotificationClient(
            authorization: .authorized,
            pending: foreign
        )
        let addition = makeNotification(index: 0, revision: 1)

        let result = try await NotificationReconciler(client: client).reconcile(
            plan: NotificationPlan(notifications: [addition]),
            appNotificationsEnabled: true
        )
        let state = await client.recordedState()

        #expect(result.scheduledIdentifiers.isEmpty)
        #expect(result.deferredIdentifiers == [addition.identifier])
        #expect(state.scheduleAttemptCount == 0)
        #expect(state.maximumPendingCount == NotificationReconciler.maximumPendingRequests)
    }

    private func makeNotification(index: Int, revision: Int) -> ScheduledNotification {
        let petID = UUID(
            uuid: (0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA,
                   0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA)
        )
        let cycleID = UUID(
            uuid: (0xBB, 0xBB, 0xBB, 0xBB, 0xBB, 0xBB, 0xBB, 0xBB,
                   0xBB, 0xBB, 0xBB, 0xBB, 0xBB, 0xBB, 0xBB, 0xBB)
        )
        return ScheduledNotification(
            identifier: LaundryNotificationIdentifier.nextAction(
                cycleID: cycleID,
                stepIndex: index
            ),
            fireDate: Date(timeIntervalSince1970: 2_000_000_000 + Double(index * 60)),
            title: "Towels are ready",
            body: "Continue the laundry cycle.",
            categoryIdentifier: .nextAction,
            includesSound: true,
            payload: NotificationPayload(
                kind: .nextAction,
                petID: petID,
                cycleID: cycleID,
                stepIndex: index,
                revision: revision
            )
        )
    }
}
