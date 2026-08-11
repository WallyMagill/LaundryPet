#if DEBUG
import Foundation

/// A process-local notification boundary used only when the app is launched by
/// UI automation. It keeps permission state and pending reminders deterministic
/// without displaying a system prompt or changing simulator-wide settings.
actor UITestingNotificationClient: NotificationClient {
    private var authorization: NotificationAuthorizationSnapshot
    private var requests: [String: PendingNotificationRequest] = [:]
    private var delivered: [String: DeliveredNotificationRequest] = [:]

    init(initialStatus: NotificationAuthorizationStatus = .notDetermined) {
        authorization = NotificationAuthorizationSnapshot(
            status: initialStatus,
            alertsEnabled: initialStatus.canSchedule,
            soundsEnabled: initialStatus.canSchedule,
            badgesEnabled: initialStatus.canSchedule
        )
    }

    func authorizationSnapshot() async -> NotificationAuthorizationSnapshot {
        authorization
    }

    func requestAuthorization() async throws -> NotificationAuthorizationSnapshot {
        authorization = .authorized
        return authorization
    }

    func registerCategories() async {}

    func pendingRequests() async -> [PendingNotificationRequest] {
        requests.values.sorted { $0.identifier < $1.identifier }
    }

    func deliveredRequests() async -> [DeliveredNotificationRequest] {
        delivered.values.sorted { $0.identifier < $1.identifier }
    }

    func schedule(_ notification: ScheduledNotification) async throws {
        requests[notification.identifier] = PendingNotificationRequest(
            identifier: notification.identifier,
            signature: notification.signature
        )
    }

    func removePendingRequests(withIdentifiers identifiers: [String]) async {
        for identifier in identifiers {
            requests.removeValue(forKey: identifier)
        }
    }

    func removeDeliveredRequests(withIdentifiers identifiers: [String]) async {
        for identifier in identifiers {
            delivered.removeValue(forKey: identifier)
        }
    }
}
#endif
