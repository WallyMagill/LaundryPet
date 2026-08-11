import Foundation
import SwiftUI

enum RoutineTemplate: String, CaseIterable, Identifiable, Sendable {
    case washDryPutAway
    case washHangDryPutAway
    case washDry
    case custom

    var id: Self { self }

    var title: String {
        switch self {
        case .washDryPutAway:
            String(localized: "Wash, dry, put away")
        case .washHangDryPutAway:
            String(localized: "Wash, hang dry, put away")
        case .washDry:
            String(localized: "Wash and dry")
        case .custom:
            String(localized: "Custom routine")
        }
    }

    var detail: String {
        switch self {
        case .washDryPutAway:
            String(localized: "A complete everyday laundry routine.")
        case .washHangDryPutAway:
            String(localized: "For delicates, linens, and air-dried loads.")
        case .washDry:
            String(localized: "A shorter routine when putting away happens separately.")
        case .custom:
            String(localized: "Choose the steps, timing, and order yourself.")
        }
    }

    var systemImage: String {
        switch self {
        case .washDryPutAway:
            "washer"
        case .washHangDryPutAway:
            "wind"
        case .washDry:
            "dryer"
        case .custom:
            "slider.horizontal.3"
        }
    }

    func makeDraft() -> RoutineEditorDraft {
        switch self {
        case .washDryPutAway:
            RoutineEditorDraft(
                name: title,
                steps: [
                    .preset(.wash),
                    .preset(.dry),
                    .preset(.putAway)
                ]
            )
        case .washHangDryPutAway:
            RoutineEditorDraft(
                name: title,
                steps: [
                    .preset(.wash),
                    .preset(.hangDry),
                    .preset(.putAway)
                ]
            )
        case .washDry:
            RoutineEditorDraft(
                name: title,
                steps: [
                    .preset(.wash),
                    .preset(.dry)
                ]
            )
        case .custom:
            RoutineEditorDraft(
                name: String(localized: "My routine"),
                steps: [
                    .preset(.wash),
                    .preset(.dry),
                    .preset(.putAway)
                ]
            )
        }
    }
}

enum RoutineStepKindDraft: String, CaseIterable, Identifiable, Sendable {
    case wash
    case dry
    case hangDry
    case putAway
    case custom

    var id: Self { self }

    var title: String {
        switch self {
        case .wash:
            String(localized: "Wash")
        case .dry:
            String(localized: "Dry")
        case .hangDry:
            String(localized: "Hang dry")
        case .putAway:
            String(localized: "Put away")
        case .custom:
            String(localized: "Custom step")
        }
    }

    var systemImage: String {
        switch self {
        case .wash:
            "washer"
        case .dry:
            "dryer"
        case .hangDry:
            "wind"
        case .putAway:
            "cabinet"
        case .custom:
            "text.badge.plus"
        }
    }

    var defaultDurationMinutes: Int? {
        switch self {
        case .wash:
            45
        case .dry:
            60
        case .hangDry:
            240
        case .putAway, .custom:
            nil
        }
    }
}

struct RoutineStepDraft: Identifiable, Equatable, Sendable {
    var id: UUID
    var kind: RoutineStepKindDraft
    var customName: String
    var isTimed: Bool
    var durationMinutes: Int?

    init(
        id: UUID = UUID(),
        kind: RoutineStepKindDraft,
        customName: String = "",
        isTimed: Bool,
        durationMinutes: Int? = nil
    ) {
        self.id = id
        self.kind = kind
        self.customName = customName
        self.isTimed = isTimed
        self.durationMinutes = isTimed ? durationMinutes : nil
    }

    static func preset(_ kind: RoutineStepKindDraft) -> Self {
        let duration: Int? = kind.defaultDurationMinutes
        return Self(
            kind: kind,
            isTimed: duration != nil,
            durationMinutes: duration
        )
    }

    var displayName: String {
        if kind == .custom {
            let trimmedName: String = customName.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmedName.isEmpty ? kind.title : trimmedName
        }
        return kind.title
    }

    var timingSummary: String {
        guard isTimed, let durationMinutes else {
            return String(localized: "Manual confirmation")
        }
        return Duration.seconds(durationMinutes * 60).formatted(
            .units(allowed: [.hours, .minutes], width: .abbreviated)
        )
    }
}

struct RoutineEditorDraft: Equatable, Sendable {
    var name: String
    var steps: [RoutineStepDraft]

    init(name: String = String(localized: "My routine"), steps: [RoutineStepDraft] = []) {
        self.name = name
        self.steps = steps
    }

    var stepSummary: String {
        steps.map(\.displayName).joined(separator: " → ")
    }

    var validationIssues: [RoutineValidationIssue] {
        var issues: [RoutineValidationIssue] = []
        let trimmedName: String = name.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmedName.isEmpty {
            issues.append(.missingName)
        }
        if steps.isEmpty {
            issues.append(.missingSteps)
        }
        if steps.count > 8 {
            issues.append(.tooManySteps)
        }

        for (index, step) in steps.enumerated() {
            if step.kind == .custom,
               step.customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                issues.append(.missingCustomStepName(index: index))
            }
            if step.isTimed,
               !(1...1_440).contains(step.durationMinutes ?? 0) {
                issues.append(.invalidDuration(index: index))
            }
        }

        return issues
    }

    var isValid: Bool { validationIssues.isEmpty }

    func normalized() -> Self {
        var result: Self = self
        result.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        result.steps = steps.map { step in
            var normalizedStep: RoutineStepDraft = step
            normalizedStep.customName = step.customName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !step.isTimed {
                normalizedStep.durationMinutes = nil
            }
            return normalizedStep
        }
        return result
    }
}

enum RoutineValidationIssue: Identifiable, Equatable, Sendable {
    case missingName
    case missingSteps
    case tooManySteps
    case missingCustomStepName(index: Int)
    case invalidDuration(index: Int)

    var id: String {
        switch self {
        case .missingName:
            "missing-name"
        case .missingSteps:
            "missing-steps"
        case .tooManySteps:
            "too-many-steps"
        case let .missingCustomStepName(index):
            "missing-custom-step-name-\(index)"
        case let .invalidDuration(index):
            "invalid-duration-\(index)"
        }
    }

    var message: String {
        switch self {
        case .missingName:
            String(localized: "Give this routine a name.")
        case .missingSteps:
            String(localized: "Add at least one laundry step.")
        case .tooManySteps:
            String(localized: "Keep the routine to eight steps or fewer.")
        case let .missingCustomStepName(index):
            String(localized: "Name step \(index + 1).")
        case let .invalidDuration(index):
            String(localized: "Set step \(index + 1) between 1 minute and 24 hours.")
        }
    }
}
