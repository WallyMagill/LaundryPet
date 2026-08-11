import Foundation

nonisolated extension LaundryDomain {
    enum LaundryCategory: Codable, Equatable, Hashable, Sendable {
        case everydayClothes
        case towels
        case sheets
        case delicates
        case activewear
        case custom(String)

        var displayName: String {
            switch self {
            case .everydayClothes:
                return String(localized: "Everyday clothes")
            case .towels:
                return String(localized: "Towels")
            case .sheets:
                return String(localized: "Sheets")
            case .delicates:
                return String(localized: "Delicates")
            case .activewear:
                return String(localized: "Activewear")
            case let .custom(name):
                return name
            }
        }
    }

    enum LaundryResponsibility: Codable, Equatable, Hashable, Sendable {
        case category(LaundryCategory)
        case person(String)

        var displayName: String {
            switch self {
            case let .category(category):
                return category.displayName
            case let .person(name):
                return name
            }
        }

        func validate() throws {
            let value: String?
            switch self {
            case let .category(.custom(name)), let .person(name):
                value = name
            case .category:
                value = nil
            }

            if let value,
               value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw LaundryDomain.Error.invalidName
            }
        }
    }

    enum CareState: String, Codable, CaseIterable, Sendable {
        case content
        case readyForCare
        case inProgress
        case waitingForYou
    }

    struct CareStatePolicy: Sendable {
        let calendar: CalendarClient

        init(calendar: CalendarClient = .live) {
            self.calendar = calendar
        }

        func state(
            for pet: Pet,
            routine: LaundryRoutine,
            activeCycle: LaundryCycle?,
            now: Date
        ) throws -> CareState {
            if let activeCycle, activeCycle.status == .active {
                guard activeCycle.petID == pet.id,
                      pet.activeCycleID == activeCycle.id else {
                    throw LaundryDomain.Error.invariantViolation("Pet and active cycle do not match")
                }
                if case .awaitingAction? = activeCycle.phase {
                    return .waitingForYou
                }
                return .inProgress
            }

            guard pet.activeCycleID == nil else {
                throw LaundryDomain.Error.invariantViolation("Pet references a missing active cycle")
            }
            guard routine.id == pet.defaultRoutineID else {
                throw LaundryDomain.Error.routineDoesNotBelongToPet
            }

            guard let dueDate = try pet.nextDueDate(
                routine: routine,
                calendar: calendar
            ) else {
                return .content
            }
            return now >= dueDate ? .readyForCare : .content
        }
    }

    struct Pet: Codable, Equatable, Hashable, Identifiable, Sendable {
        let id: UUID
        var name: String
        let createdAt: Date
        var careAnchorDate: Date
        var responsibility: LaundryResponsibility
        var characterID: String
        var defaultRoutineID: UUID
        var activeCycleID: UUID?
        var lastCompletedAt: Date?
        var completedCycleCount: Int
        var currentStreak: Int
        var longestStreak: Int

        init(
            id: UUID = UUID(),
            name: String,
            createdAt: Date,
            careAnchorDate: Date? = nil,
            responsibility: LaundryResponsibility = .category(.everydayClothes),
            characterID: String = "tumble",
            defaultRoutineID: UUID,
            activeCycleID: UUID? = nil,
            lastCompletedAt: Date? = nil,
            completedCycleCount: Int = 0,
            currentStreak: Int = 0,
            longestStreak: Int = 0
        ) throws {
            let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedName.isEmpty else { throw LaundryDomain.Error.invalidName }
            try responsibility.validate()
            let trimmedCharacterID = characterID.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedCharacterID.isEmpty else { throw LaundryDomain.Error.invalidName }
            guard completedCycleCount >= 0,
                  currentStreak >= 0,
                  longestStreak >= currentStreak else {
                throw LaundryDomain.Error.invariantViolation("Invalid pet history counters")
            }

            self.id = id
            self.name = trimmedName
            self.createdAt = createdAt
            self.careAnchorDate = careAnchorDate ?? createdAt
            self.responsibility = responsibility
            self.characterID = trimmedCharacterID
            self.defaultRoutineID = defaultRoutineID
            self.activeCycleID = activeCycleID
            self.lastCompletedAt = lastCompletedAt
            self.completedCycleCount = completedCycleCount
            self.currentStreak = currentStreak
            self.longestStreak = longestStreak
        }

        func careState(
            routine: LaundryRoutine,
            activeCycle: LaundryCycle?,
            now: Date,
            calendar: CalendarClient = .live
        ) throws -> CareState {
            try CareStatePolicy(calendar: calendar).state(
                for: self,
                routine: routine,
                activeCycle: activeCycle,
                now: now
            )
        }

        func nextDueDate(
            routine: LaundryRoutine,
            calendar: CalendarClient = .live
        ) throws -> Date? {
            let anchor = lastCompletedAt ?? careAnchorDate
            return try RecurrenceCalculator(calendar: calendar)
                .nextDueDate(after: anchor, rule: routine.recurrence)
        }
    }
}
