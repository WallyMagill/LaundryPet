import Foundation

enum LaundryResponsibilityKindDraft: String, CaseIterable, Identifiable, Sendable {
    case category
    case person

    var id: Self { self }
}

enum LaundryCategoryDraft: String, CaseIterable, Identifiable, Sendable {
    case everydayClothes
    case towels
    case sheets
    case delicates
    case activewear
    case other

    var id: Self { self }

    var title: String {
        switch self {
        case .everydayClothes:
            String(localized: "Everyday clothes")
        case .towels:
            String(localized: "Towels")
        case .sheets:
            String(localized: "Sheets")
        case .delicates:
            String(localized: "Delicates")
        case .activewear:
            String(localized: "Activewear")
        case .other:
            String(localized: "Something else")
        }
    }
}

enum PetCadenceKindDraft: String, CaseIterable, Identifiable, Sendable {
    case everyFewDays
    case weekly
    case asNeeded

    var id: Self { self }

    var title: String {
        switch self {
        case .everyFewDays:
            String(localized: "Every few days")
        case .weekly:
            String(localized: "Weekly")
        case .asNeeded:
            String(localized: "As needed")
        }
    }
}

struct PetCadenceDraft: Equatable, Sendable {
    var kind: PetCadenceKindDraft
    var intervalDays: Int
    var weekday: Int

    init(
        kind: PetCadenceKindDraft = .weekly,
        intervalDays: Int = 7,
        weekday: Int = 1
    ) {
        self.kind = kind
        self.intervalDays = intervalDays
        self.weekday = weekday
    }

    var summary: String {
        switch kind {
        case .everyFewDays:
            if intervalDays == 1 {
                return String(localized: "Every day")
            }
            return String(localized: "Every \(intervalDays) days")
        case .weekly:
            return String(localized: "Every \(weekdayName)")
        case .asNeeded:
            return String(localized: "No repeating due date")
        }
    }

    var weekdayName: String {
        let symbols: [String] = Calendar.current.weekdaySymbols
        let index: Int = min(max(weekday - 1, 0), symbols.count - 1)
        return symbols[index]
    }

    var isValid: Bool {
        switch kind {
        case .everyFewDays:
            (1...30).contains(intervalDays)
        case .weekly:
            (1...7).contains(weekday)
        case .asNeeded:
            true
        }
    }
}

struct PetEditorDraft: Equatable, Sendable {
    var companionName: String
    var responsibilityKind: LaundryResponsibilityKindDraft
    var category: LaundryCategoryDraft
    var responsibilityName: String
    var cadence: PetCadenceDraft
    var routineTemplate: RoutineTemplate
    var routine: RoutineEditorDraft

    init(
        companionName: String = "",
        responsibilityKind: LaundryResponsibilityKindDraft = .category,
        category: LaundryCategoryDraft = .everydayClothes,
        responsibilityName: String = "",
        cadence: PetCadenceDraft = PetCadenceDraft(),
        routineTemplate: RoutineTemplate = .washDryPutAway,
        routine: RoutineEditorDraft? = nil
    ) {
        self.companionName = companionName
        self.responsibilityKind = responsibilityKind
        self.category = category
        self.responsibilityName = responsibilityName
        self.cadence = cadence
        self.routineTemplate = routineTemplate
        self.routine = routine ?? routineTemplate.makeDraft()
    }

    var laundryLabel: String {
        switch responsibilityKind {
        case .category where category != .other:
            category.title
        case .category, .person:
            responsibilityName.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    var validationMessages: [String] {
        var messages: [String] = []
        if companionName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            messages.append(String(localized: "Name your companion."))
        }
        if laundryLabel.isEmpty {
            messages.append(
                responsibilityKind == .person
                    ? String(localized: "Enter the person whose laundry this companion represents.")
                    : String(localized: "Name this laundry category.")
            )
        }
        if !cadence.isValid {
            messages.append(String(localized: "Choose a valid care rhythm."))
        }
        messages.append(contentsOf: routine.validationIssues.map(\.message))
        return messages
    }

    var isValid: Bool { validationMessages.isEmpty }

    func normalized() -> Self {
        var result: Self = self
        result.companionName = companionName.trimmingCharacters(in: .whitespacesAndNewlines)
        result.responsibilityName = responsibilityName.trimmingCharacters(in: .whitespacesAndNewlines)
        result.routine = routine.normalized()
        return result
    }
}

struct PetSummaryPresentation: Identifiable, Equatable, Sendable {
    let id: UUID
    let companionName: String
    let laundryLabel: String
    let cadenceSummary: String
    let routineSummary: String
    let careSummary: String
    let characterAssetName: String
    let hasActiveCycle: Bool
    let canDelete: Bool

    init(
        id: UUID,
        companionName: String,
        laundryLabel: String,
        cadenceSummary: String,
        routineSummary: String,
        careSummary: String,
        characterAssetName: String = "TumbleSettled",
        hasActiveCycle: Bool = false,
        canDelete: Bool = true
    ) {
        self.id = id
        self.companionName = companionName
        self.laundryLabel = laundryLabel
        self.cadenceSummary = cadenceSummary
        self.routineSummary = routineSummary
        self.careSummary = careSummary
        self.characterAssetName = characterAssetName
        self.hasActiveCycle = hasActiveCycle
        self.canDelete = canDelete
    }
}

enum PetEditorMode: Equatable, Sendable {
    case add
    case edit(petID: UUID)

    var title: String {
        switch self {
        case .add:
            String(localized: "Add companion")
        case .edit:
            String(localized: "Edit companion")
        }
    }
}
