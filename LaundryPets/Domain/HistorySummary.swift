import Foundation

nonisolated extension LaundryDomain {
    struct HistorySummary: Codable, Equatable, Sendable {
        let totalCompleted: Int
        let currentStreak: Int
        let longestStreak: Int
        let averageCycleDuration: TimeInterval?
        let lastCompletedAt: Date?

        init(
            totalCompleted: Int,
            currentStreak: Int,
            longestStreak: Int,
            averageCycleDuration: TimeInterval?,
            lastCompletedAt: Date?
        ) {
            self.totalCompleted = totalCompleted
            self.currentStreak = currentStreak
            self.longestStreak = longestStreak
            self.averageCycleDuration = averageCycleDuration
            self.lastCompletedAt = lastCompletedAt
        }

        static func calculate(
            pet: Pet,
            cycles: [LaundryCycle]
        ) -> HistorySummary {
            let completed = cycles
                .filter { $0.status == .completed && $0.completedAt != nil }
                .sorted { ($0.completedAt ?? .distantPast) < ($1.completedAt ?? .distantPast) }
            let durations = completed.compactMap { cycle -> TimeInterval? in
                guard let completedAt = cycle.completedAt else { return nil }
                return max(0, completedAt.timeIntervalSince(cycle.startedAt))
            }
            let average = durations.isEmpty
                ? nil
                : durations.reduce(0, +) / Double(durations.count)

            return HistorySummary(
                totalCompleted: completed.count,
                currentStreak: pet.currentStreak,
                longestStreak: pet.longestStreak,
                averageCycleDuration: average,
                lastCompletedAt: completed.last?.completedAt
            )
        }
    }
}
