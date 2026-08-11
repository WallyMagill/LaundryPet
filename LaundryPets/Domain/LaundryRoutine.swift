import Foundation

nonisolated extension LaundryDomain {
    struct RoutineStep: Codable, Equatable, Hashable, Identifiable, Sendable {
        enum Kind: Codable, Equatable, Hashable, Sendable {
            case wash
            case dry
            case hangDry
            case putAway
            case custom(String)

            var displayName: String {
                switch self {
                case .wash:
                    return String(localized: "Wash")
                case .dry:
                    return String(localized: "Dry")
                case .hangDry:
                    return String(localized: "Hang Dry")
                case .putAway:
                    return String(localized: "Put Away")
                case let .custom(name):
                    return name
                }
            }
        }

        enum Behavior: Codable, Equatable, Hashable, Sendable {
            case timed(duration: TimeInterval)
            case manual

            var duration: TimeInterval? {
                guard case let .timed(duration) = self else { return nil }
                return duration
            }

            var isTimed: Bool {
                duration != nil
            }
        }

        let id: UUID
        let kind: Kind
        let behavior: Behavior

        init(
            id: UUID = UUID(),
            kind: Kind,
            behavior: Behavior
        ) throws {
            try Self.validate(kind: kind, behavior: behavior)
            self.id = id
            self.kind = kind
            self.behavior = behavior
        }

        var displayName: String { kind.displayName }
        var duration: TimeInterval? { behavior.duration }
        var isTimed: Bool { behavior.isTimed }

        fileprivate init(
            validatedID id: UUID = UUID(),
            kind: Kind,
            behavior: Behavior
        ) {
            self.id = id
            self.kind = kind
            self.behavior = behavior
        }

        static func validate(kind: Kind, behavior: Behavior) throws {
            if case let .custom(name) = kind,
               name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw LaundryDomain.Error.invalidCustomStepName
            }

            if case let .timed(duration) = behavior, duration <= 0 || !duration.isFinite {
                throw LaundryDomain.Error.invalidDuration(duration)
            }
        }
    }

    enum RoutinePreset: String, CaseIterable, Codable, Sendable {
        case washDryPutAway
        case washHangDryPutAway
        case washDry
    }

    struct LaundryRoutine: Codable, Equatable, Hashable, Identifiable, Sendable {
        let id: UUID
        var name: String
        var steps: [RoutineStep]
        var recurrence: RecurrenceRule

        init(
            id: UUID = UUID(),
            name: String,
            steps: [RoutineStep],
            recurrence: RecurrenceRule
        ) throws {
            let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedName.isEmpty else { throw LaundryDomain.Error.invalidName }
            try recurrence.validate()
            try Self.validateSteps(steps)

            self.id = id
            self.name = trimmedName
            self.steps = steps
            self.recurrence = recurrence
        }

        static func preset(
            _ preset: RoutinePreset,
            id: UUID = UUID(),
            recurrence: RecurrenceRule = .everyDays(7),
            washDuration: TimeInterval = 45 * 60,
            dryDuration: TimeInterval = 60 * 60
        ) throws -> LaundryRoutine {
            try recurrence.validate()
            guard washDuration > 0, washDuration.isFinite else {
                throw LaundryDomain.Error.invalidDuration(washDuration)
            }
            guard dryDuration > 0, dryDuration.isFinite else {
                throw LaundryDomain.Error.invalidDuration(dryDuration)
            }

            let wash = RoutineStep(
                validatedID: UUID(),
                kind: .wash,
                behavior: .timed(duration: washDuration)
            )
            let dry = RoutineStep(
                validatedID: UUID(),
                kind: .dry,
                behavior: .timed(duration: dryDuration)
            )
            let hangDry = RoutineStep(
                validatedID: UUID(),
                kind: .hangDry,
                behavior: .manual
            )
            let putAway = RoutineStep(
                validatedID: UUID(),
                kind: .putAway,
                behavior: .manual
            )

            let name: String
            let steps: [RoutineStep]
            switch preset {
            case .washDryPutAway:
                name = String(localized: "Wash, Dry & Put Away")
                steps = [wash, dry, putAway]
            case .washHangDryPutAway:
                name = String(localized: "Wash, Hang Dry & Put Away")
                steps = [wash, hangDry, putAway]
            case .washDry:
                name = String(localized: "Wash & Dry")
                steps = [wash, dry]
            }

            return LaundryRoutine(
                validatedID: id,
                name: name,
                steps: steps,
                recurrence: recurrence
            )
        }

        func validated() throws -> LaundryRoutine {
            try LaundryRoutine(id: id, name: name, steps: steps, recurrence: recurrence)
        }

        fileprivate init(
            validatedID id: UUID,
            name: String,
            steps: [RoutineStep],
            recurrence: RecurrenceRule
        ) {
            self.id = id
            self.name = name
            self.steps = steps
            self.recurrence = recurrence
        }

        fileprivate static func validateSteps(_ steps: [RoutineStep]) throws {
            guard !steps.isEmpty else { throw LaundryDomain.Error.emptyRoutine }

            var identifiers = Set<UUID>()
            for step in steps {
                try RoutineStep.validate(kind: step.kind, behavior: step.behavior)
                guard identifiers.insert(step.id).inserted else {
                    throw LaundryDomain.Error.duplicateStepIdentifier(step.id)
                }
            }
        }
    }

    struct RoutineSnapshot: Codable, Equatable, Hashable, Sendable {
        let sourceRoutineID: UUID
        let name: String
        let steps: [RoutineStep]

        init(routine: LaundryRoutine) {
            sourceRoutineID = routine.id
            name = routine.name
            steps = routine.steps
        }

        func validate() throws {
            guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw LaundryDomain.Error.invalidName
            }
            try LaundryRoutine.validateSteps(steps)
        }
    }
}
