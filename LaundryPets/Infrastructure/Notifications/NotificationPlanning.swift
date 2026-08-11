import Foundation

nonisolated struct NextActionNotificationInput: Equatable, Sendable {
    let petID: UUID
    let cycleID: UUID
    let stepIndex: Int
    let revision: Int?
    let petName: String
    let actionName: String
    let fireDate: Date
}

nonisolated struct DueReminderNotificationInput: Equatable, Sendable {
    let petID: UUID
    let revision: Int?
    let dueStateToken: String
    let petName: String
    let fireDate: Date
}

nonisolated struct NotificationPlanningSnapshot: Equatable, Sendable {
    let referenceDate: Date
    let notificationSoundsEnabled: Bool
    let stageCompletionRemindersEnabled: Bool
    let careDueRemindersEnabled: Bool
    let nextActions: [NextActionNotificationInput]
    let dueReminders: [DueReminderNotificationInput]
}

nonisolated enum NotificationPlanner {
    /// Leaves a small amount of system capacity for notifications outside this plan.
    static let maximumScheduledNotifications = 60

    static func plan(from snapshot: NotificationPlanningSnapshot) -> NotificationPlan {
        let nextActions = snapshot.stageCompletionRemindersEnabled
            ? nextActionNotifications(from: snapshot)
            : []
        let dueReminders = snapshot.careDueRemindersEnabled
            ? dueReminderNotifications(from: snapshot)
            : []
        let prioritized = (nextActions + dueReminders).sorted(by: isHigherPriority)
        return NotificationPlan(
            notifications: Array(prioritized.prefix(maximumScheduledNotifications))
        )
    }

    private static func nextActionNotifications(
        from snapshot: NotificationPlanningSnapshot
    ) -> [ScheduledNotification] {
        snapshot.nextActions.compactMap { input in
            guard input.fireDate > snapshot.referenceDate else { return nil }
            return ScheduledNotification(
                identifier: LaundryNotificationIdentifier.nextAction(
                    cycleID: input.cycleID,
                    stepIndex: input.stepIndex
                ),
                fireDate: input.fireDate,
                title: localizedFormat(
                    key: "notification.next_action.title_format",
                    defaultValue: "%@ is ready",
                    argument: input.petName
                ),
                body: localizedFormat(
                    key: "notification.next_action.body_format",
                    defaultValue: "Time to %@. Your next step is waiting.",
                    argument: input.actionName
                ),
                categoryIdentifier: .nextAction,
                includesSound: snapshot.notificationSoundsEnabled,
                payload: NotificationPayload(
                    kind: .nextAction,
                    petID: input.petID,
                    cycleID: input.cycleID,
                    stepIndex: input.stepIndex,
                    revision: input.revision
                )
            )
        }
    }

    private static func dueReminderNotifications(
        from snapshot: NotificationPlanningSnapshot
    ) -> [ScheduledNotification] {
        snapshot.dueReminders.compactMap { input in
            guard input.fireDate > snapshot.referenceDate else { return nil }
            return ScheduledNotification(
                identifier: LaundryNotificationIdentifier.dueReminder(petID: input.petID),
                fireDate: input.fireDate,
                title: localizedFormat(
                    key: "notification.due_reminder.title_format",
                    defaultValue: "%@ could use some care",
                    argument: input.petName
                ),
                body: String(
                    localized: "notification.due_reminder.body",
                    defaultValue: "When you are ready, start the next laundry cycle.",
                    comment: "Body for a gentle reminder that a pet's laundry is due"
                ),
                categoryIdentifier: .dueReminder,
                includesSound: snapshot.notificationSoundsEnabled,
                payload: NotificationPayload(
                    kind: .dueReminder,
                    petID: input.petID,
                    revision: input.revision,
                    dueStateToken: input.dueStateToken
                )
            )
        }
    }

    private static func isHigherPriority(
        _ lhs: ScheduledNotification,
        _ rhs: ScheduledNotification
    ) -> Bool {
        if lhs.payload.kind != rhs.payload.kind {
            return lhs.payload.kind == .nextAction
        }
        if lhs.fireDate != rhs.fireDate {
            return lhs.fireDate < rhs.fireDate
        }
        return lhs.identifier < rhs.identifier
    }

    private static func localizedFormat(
        key: StaticString,
        defaultValue: String.LocalizationValue,
        argument: String
    ) -> String {
        let format = String(localized: key, defaultValue: defaultValue)
        return String(format: format, locale: .autoupdatingCurrent, argument)
    }
}
