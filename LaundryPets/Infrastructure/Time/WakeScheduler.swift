import Foundation

nonisolated struct WakeScheduler: Sendable {
    private let sleepUntil: @Sendable (Date) async throws -> Void

    init(sleepUntil: @escaping @Sendable (Date) async throws -> Void) {
        self.sleepUntil = sleepUntil
    }

    func sleep(until date: Date) async throws {
        try await sleepUntil(date)
    }

    static let live = WakeScheduler { date in
        let delay = max(0, date.timeIntervalSinceNow)
        guard delay > 0 else { return }
        try await Task.sleep(for: .seconds(delay))
    }
}
