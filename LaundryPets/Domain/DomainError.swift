import Foundation

nonisolated extension LaundryDomain {
    enum Error: Swift.Error, Equatable, Sendable {
        case invalidName
        case invalidDuration(TimeInterval)
        case invalidRecurrence
        case emptyRoutine
        case duplicateStepIdentifier(UUID)
        case invalidCustomStepName
        case invalidStepIndex(Int)
        case invalidTransition
        case cycleAlreadyActive(petID: UUID)
        case activeCycleMustEnd(petID: UUID)
        case petNotFound(UUID)
        case routineNotFound(UUID)
        case cycleNotFound(UUID)
        case routineDoesNotBelongToPet
        case staleCycleRevision(expected: Int, actual: Int)
        case nonMonotonicTime
        case invariantViolation(String)
        case corruptedPersistence(String)
    }
}

nonisolated extension LaundryDomain.Error: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .invalidName:
            return String(localized: "Please choose a name.")
        case .invalidDuration:
            return String(localized: "Timer durations must be greater than zero.")
        case .invalidRecurrence:
            return String(localized: "Choose a valid laundry schedule.")
        case .emptyRoutine:
            return String(localized: "A laundry routine needs at least one step.")
        case .duplicateStepIdentifier:
            return String(localized: "Every routine step must be unique.")
        case .invalidCustomStepName:
            return String(localized: "Custom steps need a name.")
        case .invalidStepIndex:
            return String(localized: "The saved laundry step is no longer valid.")
        case .invalidTransition:
            return String(localized: "That action is not available right now.")
        case .cycleAlreadyActive:
            return String(localized: "This pet already has laundry in progress.")
        case .activeCycleMustEnd:
            return String(localized: "End this pet's laundry cycle before deleting it.")
        case .petNotFound:
            return String(localized: "That pet could not be found.")
        case .routineNotFound:
            return String(localized: "That routine could not be found.")
        case .cycleNotFound:
            return String(localized: "That laundry cycle could not be found.")
        case .routineDoesNotBelongToPet:
            return String(localized: "That routine belongs to a different pet.")
        case .staleCycleRevision:
            return String(localized: "This laundry cycle changed. Its latest step is now shown.")
        case .nonMonotonicTime:
            return String(localized: "The saved laundry timeline could not be restored safely.")
        case .invariantViolation:
            return String(localized: "The laundry cycle could not be restored safely.")
        case .corruptedPersistence:
            return String(localized: "Some saved laundry data could not be read.")
        }
    }
}
