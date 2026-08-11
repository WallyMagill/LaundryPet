import Foundation
import UserNotifications

nonisolated final class UNUserNotificationCenterClient: NotificationClient, @unchecked Sendable {
    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    func authorizationSnapshot() async -> NotificationAuthorizationSnapshot {
        let settings = await center.notificationSettings()
        return Self.snapshot(from: settings)
    }

    func requestAuthorization() async throws -> NotificationAuthorizationSnapshot {
        _ = try await center.requestAuthorization(options: [.alert, .badge, .sound])
        return await authorizationSnapshot()
    }

    func registerCategories() async {
        let openPet = UNNotificationAction(
            identifier: NotificationActionIdentifier.openPet.rawValue,
            title: String(
                localized: "notification.action.open_pet",
                defaultValue: "Open Laundry Pets",
                comment: "Notification action that opens the relevant pet"
            ),
            options: [.foreground]
        )
        let completeStep = UNNotificationAction(
            identifier: NotificationActionIdentifier.completeStep.rawValue,
            title: String(
                localized: "notification.action.complete_step",
                defaultValue: "Continue Cycle",
                comment: "Notification action that opens the app to complete a laundry step"
            ),
            options: [.foreground]
        )
        let startCycle = UNNotificationAction(
            identifier: NotificationActionIdentifier.startCycle.rawValue,
            title: String(
                localized: "notification.action.start_cycle",
                defaultValue: "Start a Cycle",
                comment: "Notification action that opens the app to start laundry"
            ),
            options: [.foreground]
        )

        let nextActionCategory = UNNotificationCategory(
            identifier: NotificationCategoryIdentifier.nextAction.rawValue,
            actions: [completeStep, openPet],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        let dueReminderCategory = UNNotificationCategory(
            identifier: NotificationCategoryIdentifier.dueReminder.rawValue,
            actions: [startCycle, openPet],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )

        center.setNotificationCategories([nextActionCategory, dueReminderCategory])
    }

    func pendingRequests() async -> [PendingNotificationRequest] {
        await center.pendingNotificationRequests().map { request in
            PendingNotificationRequest(
                identifier: request.identifier,
                signature: request.content.userInfo[ScheduledNotification.signatureUserInfoKey] as? String
            )
        }
    }

    func deliveredRequests() async -> [DeliveredNotificationRequest] {
        await center.deliveredNotifications().map { notification in
            let request = notification.request
            return DeliveredNotificationRequest(
                identifier: request.identifier,
                payload: try? NotificationPayload(userInfo: request.content.userInfo)
            )
        }
    }

    func schedule(_ notification: ScheduledNotification) async throws {
        guard notification.fireDate > Date() else {
            throw UNUserNotificationCenterClientError.fireDateNotInFuture
        }

        let content = UNMutableNotificationContent()
        content.title = notification.title
        content.body = notification.body
        content.categoryIdentifier = notification.categoryIdentifier.rawValue
        content.sound = notification.includesSound ? .default : nil
        var userInfo: [AnyHashable: Any] = notification.payload.userInfo
        userInfo[ScheduledNotification.signatureUserInfoKey] = notification.signature
        content.userInfo = userInfo

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        let components = calendar.dateComponents(
            [.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second],
            from: notification.fireDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(
            identifier: notification.identifier,
            content: content,
            trigger: trigger
        )
        try await center.add(request)
    }

    func removePendingRequests(withIdentifiers identifiers: [String]) async {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func removeDeliveredRequests(withIdentifiers identifiers: [String]) async {
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    private static func snapshot(
        from settings: UNNotificationSettings
    ) -> NotificationAuthorizationSnapshot {
        let status: NotificationAuthorizationStatus = switch settings.authorizationStatus {
        case .notDetermined:
            .notDetermined
        case .denied:
            .denied
        case .authorized:
            .authorized
        case .provisional:
            .provisional
        case .ephemeral:
            .ephemeral
        @unknown default:
            .unavailable
        }
        return NotificationAuthorizationSnapshot(
            status: status,
            alertsEnabled: settings.alertSetting == .enabled,
            soundsEnabled: settings.soundSetting == .enabled,
            badgesEnabled: settings.badgeSetting == .enabled
        )
    }
}

nonisolated enum UNUserNotificationCenterClientError: Error, Equatable {
    case fireDateNotInFuture
}
