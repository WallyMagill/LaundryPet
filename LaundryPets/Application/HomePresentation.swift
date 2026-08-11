import Foundation

struct HomePetPresentation: Identifiable, Equatable, Sendable {
    let id: UUID
    let name: String
    let laundryLabel: String
}

enum HomeCareState: String, Equatable, Sendable {
    case settled
    case due
    case timing
    case awaitingAction
    case celebrating

    var characterAssetName: String {
        switch self {
        case .settled:
            "TumbleSettled"
        case .due:
            "TumbleDue"
        case .timing:
            "TumbleTiming"
        case .awaitingAction:
            "TumbleAwaiting"
        case .celebrating:
            "TumbleCelebrating"
        }
    }
}

enum HomeStageStatus: Equatable, Sendable {
    case completed
    case current
    case upcoming
}

struct HomeStagePresentation: Identifiable, Equatable, Sendable {
    let id: UUID
    let title: String
    let symbolName: String
    let detail: String?
    let status: HomeStageStatus
}

enum HomePrimaryActionKind: Equatable, Sendable {
    case startCycle
    case advanceCycle
    case completeCycle
}

struct HomeActionPresentation: Equatable, Sendable {
    let kind: HomePrimaryActionKind
    let title: String
    let symbolName: String
    let isEnabled: Bool
}

struct HomeAnnouncementPresentation: Identifiable, Equatable, Sendable {
    let id: UUID
    let message: String
}

struct HomeScreenPresentation: Equatable, Sendable {
    let pets: [HomePetPresentation]
    let selectedPetID: UUID?
    let careState: HomeCareState
    let statusTitle: String
    let statusDetail: String
    let deadline: Date?
    let stages: [HomeStagePresentation]
    let primaryAction: HomeActionPresentation?
    let canAddTime: Bool
    let canCancelCycle: Bool
    let isWorking: Bool
    let progressMessage: String?
    let announcement: HomeAnnouncementPresentation?
    let historySummary: String?
    let streakSummary: String?

    var selectedPet: HomePetPresentation? {
        guard let selectedPetID else {
            return pets.first
        }
        return pets.first(where: { $0.id == selectedPetID }) ?? pets.first
    }

    static let empty = HomeScreenPresentation(
        pets: [],
        selectedPetID: nil,
        careState: .settled,
        statusTitle: "",
        statusDetail: "",
        deadline: nil,
        stages: [],
        primaryAction: nil,
        canAddTime: false,
        canCancelCycle: false,
        isWorking: false,
        progressMessage: nil,
        announcement: nil,
        historySummary: nil,
        streakSummary: nil
    )
}
