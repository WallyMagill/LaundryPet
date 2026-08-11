@testable import LaundryPets

actor RecordingNotificationClient: NotificationClient {
    private var authorization: NotificationAuthorizationSnapshot
    private var pending: [PendingNotificationRequest]
    private var delivered: [DeliveredNotificationRequest]
    private var scheduled: [ScheduledNotification] = []
    private var removed: [[String]] = []
    private var removedDelivered: [[String]] = []
    private var categoryRegistrationCount = 0
    private var scheduleAttemptCount = 0
    private var maximumPendingCount: Int
    private let scheduleFailureAtAttempt: Int?

    init(
        authorization: NotificationAuthorizationSnapshot,
        pending: [PendingNotificationRequest] = [],
        delivered: [DeliveredNotificationRequest] = [],
        scheduleFailureAtAttempt: Int? = nil
    ) {
        self.authorization = authorization
        self.pending = pending
        self.delivered = delivered
        maximumPendingCount = pending.count
        self.scheduleFailureAtAttempt = scheduleFailureAtAttempt
    }

    func authorizationSnapshot() async -> NotificationAuthorizationSnapshot {
        authorization
    }

    func requestAuthorization() async throws -> NotificationAuthorizationSnapshot {
        authorization = NotificationAuthorizationSnapshot(
            status: .authorized,
            alertsEnabled: true,
            soundsEnabled: true,
            badgesEnabled: true
        )
        return authorization
    }

    func registerCategories() async {
        categoryRegistrationCount += 1
    }

    func pendingRequests() async -> [PendingNotificationRequest] {
        pending
    }

    func deliveredRequests() async -> [DeliveredNotificationRequest] {
        delivered
    }

    func schedule(_ notification: ScheduledNotification) async throws {
        let attempt = scheduleAttemptCount
        scheduleAttemptCount += 1
        if attempt == scheduleFailureAtAttempt {
            throw RecordingNotificationClientError.scheduleFailed
        }
        scheduled.append(notification)
        pending.removeAll { $0.identifier == notification.identifier }
        pending.append(
            PendingNotificationRequest(
                identifier: notification.identifier,
                signature: notification.signature
            )
        )
        maximumPendingCount = max(maximumPendingCount, pending.count)
    }

    func removePendingRequests(withIdentifiers identifiers: [String]) async {
        removed.append(identifiers)
        let identifierSet = Set(identifiers)
        pending.removeAll { identifierSet.contains($0.identifier) }
    }

    func removeDeliveredRequests(withIdentifiers identifiers: [String]) async {
        removedDelivered.append(identifiers)
        let identifierSet = Set(identifiers)
        delivered.removeAll { identifierSet.contains($0.identifier) }
    }

    func recordedState() -> RecordingNotificationClientState {
        RecordingNotificationClientState(
            pending: pending,
            delivered: delivered,
            scheduled: scheduled,
            removed: removed,
            removedDelivered: removedDelivered,
            categoryRegistrationCount: categoryRegistrationCount,
            scheduleAttemptCount: scheduleAttemptCount,
            maximumPendingCount: maximumPendingCount
        )
    }
}

struct RecordingNotificationClientState: Equatable, Sendable {
    let pending: [PendingNotificationRequest]
    let delivered: [DeliveredNotificationRequest]
    let scheduled: [ScheduledNotification]
    let removed: [[String]]
    let removedDelivered: [[String]]
    let categoryRegistrationCount: Int
    let scheduleAttemptCount: Int
    let maximumPendingCount: Int
}

enum RecordingNotificationClientError: Error {
    case scheduleFailed
}
