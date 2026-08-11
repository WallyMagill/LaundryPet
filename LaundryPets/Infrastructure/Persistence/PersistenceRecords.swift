import Foundation
import SwiftData

@Model
final class PetRecord {
    @Attribute(.unique) var id: UUID
    var name: String
    var createdAt: Date
    var careAnchorDate: Date
    var responsibilityData: Data
    var characterID: String
    var defaultRoutineID: UUID
    var activeCycleID: UUID?
    var lastCompletedAt: Date?
    var completedCycleCount: Int
    var currentStreak: Int
    var longestStreak: Int

    init(
        id: UUID,
        name: String,
        createdAt: Date,
        careAnchorDate: Date,
        responsibilityData: Data,
        characterID: String,
        defaultRoutineID: UUID,
        activeCycleID: UUID?,
        lastCompletedAt: Date?,
        completedCycleCount: Int,
        currentStreak: Int,
        longestStreak: Int
    ) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.careAnchorDate = careAnchorDate
        self.responsibilityData = responsibilityData
        self.characterID = characterID
        self.defaultRoutineID = defaultRoutineID
        self.activeCycleID = activeCycleID
        self.lastCompletedAt = lastCompletedAt
        self.completedCycleCount = completedCycleCount
        self.currentStreak = currentStreak
        self.longestStreak = longestStreak
    }
}
@Model
final class RoutineRecord {
    @Attribute(.unique) var id: UUID
    var petID: UUID
    var name: String
    var recurrenceData: Data
    var stepsData: Data
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID,
        petID: UUID,
        name: String,
        recurrenceData: Data,
        stepsData: Data,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.petID = petID
        self.name = name
        self.recurrenceData = recurrenceData
        self.stepsData = stepsData
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

@Model
final class CycleRecord {
    @Attribute(.unique) var id: UUID
    var petID: UUID
    /// JSON-encoded `LaundryDomain.RoutineSnapshot`.
    var routineSnapshotData: Data
    var statusRawValue: String
    /// JSON-encoded `LaundryDomain.CyclePhase`; nil only for terminal cycles.
    var phaseData: Data?
    var revision: Int
    var lastEventSequence: Int
    var startedAt: Date
    var updatedAt: Date
    var completedAt: Date?
    var cancelledAt: Date?
    var cancellationReason: String?

    init(
        id: UUID,
        petID: UUID,
        routineSnapshotData: Data,
        statusRawValue: String,
        phaseData: Data?,
        revision: Int,
        lastEventSequence: Int,
        startedAt: Date,
        updatedAt: Date,
        completedAt: Date?,
        cancelledAt: Date?,
        cancellationReason: String?
    ) {
        self.id = id
        self.petID = petID
        self.routineSnapshotData = routineSnapshotData
        self.statusRawValue = statusRawValue
        self.phaseData = phaseData
        self.revision = revision
        self.lastEventSequence = lastEventSequence
        self.startedAt = startedAt
        self.updatedAt = updatedAt
        self.completedAt = completedAt
        self.cancelledAt = cancelledAt
        self.cancellationReason = cancellationReason
    }
}

/// Durable marker that makes the one-active-cycle-per-pet invariant explicit
/// in the persisted model. Store instances also serialize lease creation so
/// SwiftData's unique-value upsert behavior cannot turn a race into an orphan
/// active cycle.
@Model
final class ActiveCycleLeaseRecord {
    @Attribute(.unique) var petID: UUID
    @Attribute(.unique) var cycleID: UUID
    var createdAt: Date

    init(
        petID: UUID,
        cycleID: UUID,
        createdAt: Date
    ) {
        self.petID = petID
        self.cycleID = cycleID
        self.createdAt = createdAt
    }
}

@Model
final class CycleEventRecord {
    @Attribute(.unique) var id: UUID
    /// Hard uniqueness boundary for `(cycleID, sequence)`.
    @Attribute(.unique) var sequenceKey: String
    var cycleID: UUID
    var petID: UUID
    var kindRawValue: String
    var sequence: Int
    var occurredAt: Date
    var stepIndex: Int?
    var addedTime: TimeInterval?
    var note: String?

    init(
        id: UUID,
        cycleID: UUID,
        petID: UUID,
        kindRawValue: String,
        sequence: Int,
        occurredAt: Date,
        stepIndex: Int?,
        addedTime: TimeInterval?,
        note: String?
    ) {
        self.id = id
        sequenceKey = "\(cycleID.uuidString.lowercased()):\(sequence)"
        self.cycleID = cycleID
        self.petID = petID
        self.kindRawValue = kindRawValue
        self.sequence = sequence
        self.occurredAt = occurredAt
        self.stepIndex = stepIndex
        self.addedTime = addedTime
        self.note = note
    }
}
