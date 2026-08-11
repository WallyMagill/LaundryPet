import OSLog
import UIKit
import UserNotifications

nonisolated struct AppNotificationResponse: Sendable {
    let payload: NotificationPayload
    let action: NotificationResponseAction
}

nonisolated extension NotificationResponseAction {
    init?(systemActionIdentifier: String) {
        switch systemActionIdentifier {
        case UNNotificationDefaultActionIdentifier:
            self = .defaultOpen
        case NotificationActionIdentifier.openPet.rawValue:
            self = .openPet
        case NotificationActionIdentifier.completeStep.rawValue:
            self = .completeStep
        case NotificationActionIdentifier.startCycle.rawValue:
            self = .startCycle
        case UNNotificationDismissActionIdentifier:
            return nil
        default:
            return nil
        }
    }
}

nonisolated final class NotificationResponseInbox: @unchecked Sendable {
    let responses: AsyncStream<AppNotificationResponse>
    private let continuation: AsyncStream<AppNotificationResponse>.Continuation
    private static let logger = Logger(
        subsystem: "dev.waltermagill.LaundryPets",
        category: "NotificationResponseInbox"
    )

    init() {
        let stream = AsyncStream<AppNotificationResponse>.makeStream(
            bufferingPolicy: .unbounded
        )
        responses = stream.stream
        continuation = stream.continuation
    }

    @discardableResult
    func send(_ response: AppNotificationResponse) -> Bool {
        switch continuation.yield(response) {
        case .enqueued:
            return true
        case .dropped:
            Self.logger.fault("A notification response was unexpectedly dropped")
            return false
        case .terminated:
            Self.logger.error("A notification response arrived after the inbox terminated")
            return false
        @unknown default:
            Self.logger.fault("A notification response produced an unknown inbox result")
            return false
        }
    }
}

nonisolated final class NotificationAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let inbox = NotificationResponseInbox()
    private static let logger = Logger(
        subsystem: "dev.waltermagill.LaundryPets",
        category: "NotificationAppDelegate"
    )

    @MainActor
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let payload: NotificationPayload
        do {
            payload = try NotificationPayload(
                userInfo: response.notification.request.content.userInfo
            )
        } catch {
            Self.logger.error(
                "Ignoring malformed notification payload: \(String(describing: error), privacy: .public)"
            )
            return
        }
        guard let action = NotificationResponseAction(
            systemActionIdentifier: response.actionIdentifier
        ) else {
            if response.actionIdentifier != UNNotificationDismissActionIdentifier {
                Self.logger.notice(
                    "Ignoring unknown notification action: \(response.actionIdentifier, privacy: .public)"
                )
            }
            return
        }
        inbox.send(
            AppNotificationResponse(
                payload: payload,
                action: action
            )
        )
    }
}
