import Foundation

nonisolated enum NotificationReconciliationDisposition: Equatable, Sendable {
    case applied
    case disabledByPreference
    case authorizationDenied
    case authorizationNotDetermined
    case authorizationUnavailable
}

nonisolated struct NotificationReconciliationResult: Equatable, Sendable {
    let disposition: NotificationReconciliationDisposition
    let authorization: NotificationAuthorizationSnapshot
    let removedIdentifiers: [String]
    let scheduledIdentifiers: [String]
    let unchangedIdentifiers: [String]
    let deferredIdentifiers: [String]
}

nonisolated struct NotificationReconciler: Sendable {
    /// UserNotifications retains at most 64 pending requests for an application.
    static let maximumPendingRequests = 64

    private let client: any NotificationClient

    init(client: any NotificationClient) {
        self.client = client
    }

    func reconcile(
        plan: NotificationPlan,
        appNotificationsEnabled: Bool
    ) async throws -> NotificationReconciliationResult {
        await client.registerCategories()

        let authorization = await client.authorizationSnapshot()
        let pending = await client.pendingRequests()
        let appOwnedPending = pending.filter(\.isAppOwned)

        guard appNotificationsEnabled else {
            return await clear(
                appOwnedPending,
                disposition: .disabledByPreference,
                authorization: authorization
            )
        }

        guard authorization.status.canSchedule else {
            return await clear(
                appOwnedPending,
                disposition: blockedDisposition(for: authorization.status),
                authorization: authorization
            )
        }

        let diff = makeDiff(plan: plan, pending: appOwnedPending)
        let pendingIdentifiers = Set(pending.map(\.identifier))
        let replacements = diff.toSchedule.filter {
            pendingIdentifiers.contains($0.identifier)
        }
        let additions = diff.toSchedule.filter {
            !pendingIdentifiers.contains($0.identifier)
        }

        // Replacing an identifier does not consume a new system slot. Do that first so
        // an ordinary scheduling failure leaves all unrelated reminders untouched.
        for notification in replacements {
            try await client.schedule(notification)
        }

        // Make only the room that is strictly required before adding new identifiers.
        // The remaining stale reminders stay in place until every addition succeeds.
        let removalsNeededForCapacity = max(
            0,
            pendingIdentifiers.count + additions.count - Self.maximumPendingRequests
        )
        let preRemovalIdentifiers = Array(
            diff.staleIdentifiers.prefix(removalsNeededForCapacity)
        )
        if !preRemovalIdentifiers.isEmpty {
            await client.removePendingRequests(withIdentifiers: preRemovalIdentifiers)
        }

        let countAfterPreRemoval = pendingIdentifiers.count - preRemovalIdentifiers.count
        let availableAdditionCount = max(
            0,
            Self.maximumPendingRequests - countAfterPreRemoval
        )
        let additionsToSchedule = Array(additions.prefix(availableAdditionCount))
        let deferredAdditions = Array(additions.dropFirst(additionsToSchedule.count))

        for notification in additionsToSchedule {
            try await client.schedule(notification)
        }

        let preRemovalSet = Set(preRemovalIdentifiers)
        let remainingStaleIdentifiers = diff.staleIdentifiers.filter {
            !preRemovalSet.contains($0)
        }
        if !remainingStaleIdentifiers.isEmpty {
            await client.removePendingRequests(withIdentifiers: remainingStaleIdentifiers)
        }

        return NotificationReconciliationResult(
            disposition: .applied,
            authorization: authorization,
            removedIdentifiers: diff.staleIdentifiers,
            scheduledIdentifiers: (replacements + additionsToSchedule).map(\.identifier),
            unchangedIdentifiers: diff.unchangedIdentifiers,
            deferredIdentifiers: deferredAdditions.map(\.identifier)
        )
    }

    private func makeDiff(
        plan: NotificationPlan,
        pending: [PendingNotificationRequest]
    ) -> ReconciliationDiff {
        let desiredByID = Dictionary(uniqueKeysWithValues: plan.notifications.map {
            ($0.identifier, $0)
        })
        let pendingByID = Dictionary(uniqueKeysWithValues: pending.map {
            ($0.identifier, $0)
        })
        let stale = pending
            .filter { desiredByID[$0.identifier] == nil }
            .map(\.identifier)
            .sorted()
        let unchanged = pending.compactMap { request -> String? in
            guard let desired = desiredByID[request.identifier],
                  desired.signature == request.signature else { return nil }
            return request.identifier
        }
        .sorted()
        let toSchedule = plan.notifications.filter { desired in
            pendingByID[desired.identifier]?.signature != desired.signature
        }
        return ReconciliationDiff(
            staleIdentifiers: stale,
            toSchedule: toSchedule,
            unchangedIdentifiers: unchanged
        )
    }

    private func blockedDisposition(
        for status: NotificationAuthorizationStatus
    ) -> NotificationReconciliationDisposition {
        switch status {
        case .denied:
            .authorizationDenied
        case .notDetermined:
            .authorizationNotDetermined
        case .unavailable, .authorized, .provisional, .ephemeral:
            .authorizationUnavailable
        }
    }

    private func clear(
        _ pending: [PendingNotificationRequest],
        disposition: NotificationReconciliationDisposition,
        authorization: NotificationAuthorizationSnapshot
    ) async -> NotificationReconciliationResult {
        let identifiers = Array(Set(pending.map(\.identifier))).sorted()
        if !identifiers.isEmpty {
            await client.removePendingRequests(withIdentifiers: identifiers)
        }
        return NotificationReconciliationResult(
            disposition: disposition,
            authorization: authorization,
            removedIdentifiers: identifiers,
            scheduledIdentifiers: [],
            unchangedIdentifiers: [],
            deferredIdentifiers: []
        )
    }
}

nonisolated private struct ReconciliationDiff {
    let staleIdentifiers: [String]
    let toSchedule: [ScheduledNotification]
    let unchangedIdentifiers: [String]
}
