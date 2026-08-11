import Foundation
import Testing
import UserNotifications
@testable import LaundryPets

struct NotificationPayloadTests {
    @Test("Payload metadata survives the UserNotifications property-list boundary")
    func payloadRoundTrip() throws {
        let payload = NotificationPayload(
            kind: .nextAction,
            petID: Self.petID,
            cycleID: Self.cycleID,
            stepIndex: 2,
            revision: 17
        )
        var userInfo: [AnyHashable: Any] = [:]
        for (key, value) in payload.userInfo {
            userInfo[key] = value
        }

        let decoded = try NotificationPayload(userInfo: userInfo)

        #expect(decoded == payload)
    }

    @Test("Due payload carries an exact due-state token")
    func duePayloadRoundTrip() throws {
        let token = DueReminderStateToken.make(
            facts: DueReminderStateFacts(
                petID: Self.petID,
                routineStateToken: "routine-v1",
                careAnchorDate: Date(timeIntervalSinceReferenceDate: 100),
                lastCompletedAt: Date(timeIntervalSinceReferenceDate: 200),
                completedCycleCount: 3,
                nextDueDate: Date(timeIntervalSinceReferenceDate: 123_456.789)
            )
        )
        let payload = NotificationPayload(
            kind: .dueReminder,
            petID: Self.petID,
            dueStateToken: token
        )

        let decoded = try NotificationPayload(userInfo: payload.userInfo)

        #expect(decoded == payload)
        #expect(decoded.dueStateToken == token)
    }

    @Test("Any due-state fact changes the exact reminder token")
    func dueStateTokenCoversRoutineAndCareFacts() {
        let baseline = dueStateToken(routineStateToken: "routine-v1")

        #expect(dueStateToken(routineStateToken: "routine-v2") != baseline)
        #expect(
            dueStateToken(
                routineStateToken: "routine-v1",
                completedCycleCount: 4
            ) != baseline
        )
    }

    @Test("Old payload versions and due reminders without a token are rejected")
    func rejectsStaleAndIncompletePayloads() {
        let versionOne = NotificationPayload(
            version: 1,
            kind: .dueReminder,
            petID: Self.petID,
            dueStateToken: "old-state"
        )
        let missingToken = NotificationPayload(
            kind: .dueReminder,
            petID: Self.petID
        )
        let missingNextActionRevision = NotificationPayload(
            kind: .nextAction,
            petID: Self.petID,
            cycleID: Self.cycleID,
            stepIndex: 0
        )

        #expect(throws: NotificationPayloadError.unsupportedVersion(1)) {
            try NotificationPayload(userInfo: versionOne.userInfo)
        }
        #expect(
            throws: NotificationPayloadError.missingValue(
                NotificationPayload.UserInfoKey.dueStateToken
            )
        ) {
            try NotificationPayload(userInfo: missingToken.userInfo)
        }
        #expect(
            throws: NotificationPayloadError.missingValue(
                NotificationPayload.UserInfoKey.revision
            )
        ) {
            try NotificationPayload(userInfo: missingNextActionRevision.userInfo)
        }
    }

    @Test("System response identifiers map only to supported semantic actions")
    func semanticResponseActions() {
        #expect(
            NotificationResponseAction(
                systemActionIdentifier: UNNotificationDefaultActionIdentifier
            ) == .defaultOpen
        )
        #expect(
            NotificationResponseAction(
                systemActionIdentifier: NotificationActionIdentifier.openPet.rawValue
            ) == .openPet
        )
        #expect(
            NotificationResponseAction(
                systemActionIdentifier: NotificationActionIdentifier.completeStep.rawValue
            ) == .completeStep
        )
        #expect(
            NotificationResponseAction(
                systemActionIdentifier: NotificationActionIdentifier.startCycle.rawValue
            ) == .startCycle
        )
        #expect(
            NotificationResponseAction(
                systemActionIdentifier: UNNotificationDismissActionIdentifier
            ) == nil
        )
        #expect(NotificationResponseAction(systemActionIdentifier: "unknown") == nil)
    }

    @Test("Response inbox accepts bursts without dropping actions")
    func responseInboxIsLossless() {
        let inbox = NotificationResponseInbox()
        let response = AppNotificationResponse(
            payload: NotificationPayload(
                kind: .dueReminder,
                petID: Self.petID,
                dueStateToken: "current-state"
            ),
            action: .openPet
        )

        let accepted = (0..<32).map { _ in inbox.send(response) }

        #expect(accepted.allSatisfy { $0 })
    }

    @Test("Identifiers are stable for a logical notification slot")
    func stableIdentifiers() {
        let petID = Self.petID
        let cycleID = Self.cycleID

        let first = LaundryNotificationIdentifier.nextAction(
            cycleID: cycleID,
            stepIndex: 1
        )
        let second = LaundryNotificationIdentifier.nextAction(
            cycleID: cycleID,
            stepIndex: 1
        )

        #expect(first == second)
        #expect(LaundryNotificationIdentifier.isAppOwned(first))
        #expect(
            LaundryNotificationIdentifier.dueReminder(petID: petID)
                == LaundryNotificationIdentifier.dueReminder(petID: petID)
        )
    }

    @Test("Planner honors reminder flags and ignores elapsed deadlines")
    func planningFlagsAndElapsedDeadlines() {
        let now = Date(timeIntervalSince1970: 2_000_000_000)
        let petID = Self.petID
        let cycleID = Self.cycleID
        let snapshot = NotificationPlanningSnapshot(
            referenceDate: now,
            notificationSoundsEnabled: false,
            stageCompletionRemindersEnabled: true,
            careDueRemindersEnabled: false,
            nextActions: [
                NextActionNotificationInput(
                    petID: petID,
                    cycleID: cycleID,
                    stepIndex: 0,
                    revision: 1,
                    petName: "Towels",
                    actionName: "move the load to the dryer",
                    fireDate: now.addingTimeInterval(600)
                ),
                NextActionNotificationInput(
                    petID: petID,
                    cycleID: cycleID,
                    stepIndex: 1,
                    revision: 1,
                    petName: "Towels",
                    actionName: "put the load away",
                    fireDate: now.addingTimeInterval(-1)
                )
            ],
            dueReminders: [
                DueReminderNotificationInput(
                    petID: petID,
                    revision: 1,
                    dueStateToken: DueReminderStateToken.make(
                        facts: DueReminderStateFacts(
                            petID: petID,
                            routineStateToken: "routine-v1",
                            careAnchorDate: now,
                            lastCompletedAt: nil,
                            completedCycleCount: 0,
                            nextDueDate: now.addingTimeInterval(1_200)
                        )
                    ),
                    petName: "Towels",
                    fireDate: now.addingTimeInterval(1_200)
                )
            ]
        )

        let plan = NotificationPlanner.plan(from: snapshot)

        #expect(plan.notifications.count == 1)
        #expect(plan.notifications.first?.payload.kind == .nextAction)
        #expect(plan.notifications.first?.includesSound == false)
    }

    @Test("Planner forwards the exact due-state token")
    func plannerForwardsDueStateToken() {
        let now = Date(timeIntervalSince1970: 2_000_000_000)
        let token = dueStateToken(routineStateToken: "routine-v1")
        let input = DueReminderNotificationInput(
            petID: Self.petID,
            revision: nil,
            dueStateToken: token,
            petName: "Towels",
            fireDate: now.addingTimeInterval(600)
        )
        let snapshot = NotificationPlanningSnapshot(
            referenceDate: now,
            notificationSoundsEnabled: true,
            stageCompletionRemindersEnabled: false,
            careDueRemindersEnabled: true,
            nextActions: [],
            dueReminders: [input]
        )

        let notification = NotificationPlanner.plan(from: snapshot).notifications.first

        #expect(notification?.payload.dueStateToken == token)
    }

    private static let petID = UUID(
        uuid: (0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA,
               0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA)
    )
    private static let cycleID = UUID(
        uuid: (0xBB, 0xBB, 0xBB, 0xBB, 0xBB, 0xBB, 0xBB, 0xBB,
               0xBB, 0xBB, 0xBB, 0xBB, 0xBB, 0xBB, 0xBB, 0xBB)
    )

    private func dueStateToken(
        routineStateToken: String,
        completedCycleCount: Int = 3
    ) -> String {
        DueReminderStateToken.make(
            facts: DueReminderStateFacts(
                petID: Self.petID,
                routineStateToken: routineStateToken,
                careAnchorDate: Date(timeIntervalSinceReferenceDate: 100),
                lastCompletedAt: Date(timeIntervalSinceReferenceDate: 200),
                completedCycleCount: completedCycleCount,
                nextDueDate: Date(timeIntervalSinceReferenceDate: 300)
            )
        )
    }
}
