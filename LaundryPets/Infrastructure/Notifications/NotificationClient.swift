import Foundation

nonisolated protocol NotificationClient: Sendable {
    func authorizationSnapshot() async -> NotificationAuthorizationSnapshot
    func requestAuthorization() async throws -> NotificationAuthorizationSnapshot
    func registerCategories() async
    func pendingRequests() async -> [PendingNotificationRequest]
    func deliveredRequests() async -> [DeliveredNotificationRequest]
    func schedule(_ notification: ScheduledNotification) async throws
    func removePendingRequests(withIdentifiers identifiers: [String]) async
    func removeDeliveredRequests(withIdentifiers identifiers: [String]) async
}
