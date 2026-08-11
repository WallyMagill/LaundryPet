import Foundation

nonisolated struct ClockClient: Sendable {
    var now: @Sendable () -> Date

    init(now: @escaping @Sendable () -> Date) {
        self.now = now
    }

    static let live = ClockClient(now: Date.init)

    static func constant(_ date: Date) -> ClockClient {
        ClockClient(now: { date })
    }
}
