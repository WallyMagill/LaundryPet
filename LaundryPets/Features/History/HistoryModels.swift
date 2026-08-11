import Foundation

enum HistoryViewState: Equatable, Sendable {
    case loading
    case loaded(HistoryPresentation)
    case failed(message: String)
}

struct HistoryPresentation: Equatable, Sendable {
    let entries: [HistoryEntryPresentation]
    let completedLoadCount: Int
    let currentStreak: Int
    let averageElapsedTime: TimeInterval?
    let showsPetNames: Bool

}
enum HistoryEntryOutcome: Equatable, Sendable {
    case completed
    case cancelled

    var title: String {
        switch self {
        case .completed:
            String(localized: "Completed")
        case .cancelled:
            String(localized: "Ended early")
        }
    }

    var systemImage: String {
        switch self {
        case .completed:
            "checkmark.circle"
        case .cancelled:
            "stop.circle"
        }
    }
}

struct HistoryEntryPresentation: Identifiable, Equatable, Sendable {
    let id: UUID
    let petID: UUID
    let companionName: String
    let laundryLabel: String
    let routineName: String
    let startedAt: Date
    let endedAt: Date
    let outcome: HistoryEntryOutcome
    let steps: [HistoryStepPresentation]

    var elapsedTime: TimeInterval {
        max(0, endedAt.timeIntervalSince(startedAt))
    }

    init(
        id: UUID,
        petID: UUID,
        companionName: String,
        laundryLabel: String,
        routineName: String,
        startedAt: Date,
        endedAt: Date,
        outcome: HistoryEntryOutcome,
        steps: [HistoryStepPresentation]
    ) {
        self.id = id
        self.petID = petID
        self.companionName = companionName
        self.laundryLabel = laundryLabel
        self.routineName = routineName
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.outcome = outcome
        self.steps = steps
    }
}

struct HistoryStepPresentation: Identifiable, Equatable, Sendable {
    let id: UUID
    let name: String
    let startedAt: Date?
    let endedAt: Date?
    let plannedDuration: TimeInterval?

    var elapsedTime: TimeInterval? {
        guard let startedAt, let endedAt else { return nil }
        return max(0, endedAt.timeIntervalSince(startedAt))
    }

    var wasTimed: Bool { plannedDuration != nil }

    init(
        id: UUID = UUID(),
        name: String,
        startedAt: Date?,
        endedAt: Date?,
        plannedDuration: TimeInterval?
    ) {
        self.id = id
        self.name = name
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.plannedDuration = plannedDuration
    }
}
