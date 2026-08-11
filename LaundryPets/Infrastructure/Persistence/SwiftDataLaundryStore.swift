import Foundation
import SwiftData

actor ActiveCycleLeaseCoordinator {
    private struct Waiter {
        let id: UUID
        let continuation: CheckedContinuation<Void, any Error>
    }

    static let shared = ActiveCycleLeaseCoordinator()

    private var heldPetIDs: Set<UUID> = []
    private var waiters: [UUID: [Waiter]] = [:]

    func acquire(petID: UUID) async throws {
        try Task.checkCancellation()
        guard heldPetIDs.contains(petID) else {
            heldPetIDs.insert(petID)
            return
        }

        let waiterID = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                waiters[petID, default: []].append(Waiter(
                    id: waiterID,
                    continuation: continuation
                ))
            }
        } onCancel: {
            Task {
                await self.cancelWaiter(id: waiterID, petID: petID)
            }
        }
    }

    func release(petID: UUID) {
        guard var queued = waiters[petID], !queued.isEmpty else {
            heldPetIDs.remove(petID)
            waiters[petID] = nil
            return
        }

        let next = queued.removeFirst()
        waiters[petID] = queued.isEmpty ? nil : queued
        next.continuation.resume()
    }

    func queuedRequestCount(petID: UUID) -> Int {
        waiters[petID]?.count ?? 0
    }

    private func cancelWaiter(id: UUID, petID: UUID) {
        guard var queued = waiters[petID],
              let index = queued.firstIndex(where: { $0.id == id }) else {
            return
        }
        let cancelled = queued.remove(at: index)
        waiters[petID] = queued.isEmpty ? nil : queued
        cancelled.continuation.resume(throwing: CancellationError())
    }
}

@ModelActor
actor SwiftDataLaundryStore: LaundryStore {
    private let stateMachine = LaundryDomain.CycleStateMachine()

    #if DEBUG
    private var injectedTransactionFailure: LaundryDomain.Error?
    #endif
}

extension SwiftDataLaundryStore {
    #if DEBUG
    /// Test-only failpoint that throws after an operation mutates its context
    /// but before `save()`, exercising the real rollback boundary.
    func failNextTransactionForTesting(
        with error: LaundryDomain.Error = .invariantViolation(
            "Injected transaction failure"
        )
    ) {
        injectedTransactionFailure = error
    }
    #endif

    func fetchPets() async throws -> [LaundryDomain.Pet] {
        try modelContext.fetch(FetchDescriptor<PetRecord>())
            .map { try validatedDomainPet($0) }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func fetchPet(id: UUID) async throws -> LaundryDomain.Pet? {
        guard let record = try petRecord(id: id) else { return nil }
        return try validatedDomainPet(record)
    }

    @discardableResult
    func createPet(
        _ pet: LaundryDomain.Pet,
        routine: LaundryDomain.LaundryRoutine
    ) async throws -> LaundryDomain.Pet {
        let validPet = try validated(pet)
        let validRoutine = try routine.validated()
        guard validPet.defaultRoutineID == validRoutine.id else {
            throw LaundryDomain.Error.invariantViolation("The initial routine must be the pet's default")
        }
        guard validPet.activeCycleID == nil else {
            throw LaundryDomain.Error.invariantViolation("A new pet cannot begin with an active cycle")
        }
        guard try petRecord(id: validPet.id) == nil else {
            throw LaundryDomain.Error.invariantViolation("A pet with this identifier already exists")
        }
        guard try routineRecord(id: validRoutine.id) == nil else {
            throw LaundryDomain.Error.invariantViolation("A routine with this identifier already exists")
        }

        return try transaction {
            let petRecord = try PetRecord(domain: validPet)
            let routineRecord = try RoutineRecord(
                domain: validRoutine,
                petID: validPet.id,
                now: validPet.createdAt
            )
            modelContext.insert(petRecord)
            modelContext.insert(routineRecord)
            return try petRecord.domainValue()
        }
    }

    @discardableResult
    func updatePet(_ pet: LaundryDomain.Pet) async throws -> LaundryDomain.Pet {
        let validPet = try validated(pet)
        guard let record = try petRecord(id: pet.id) else {
            throw LaundryDomain.Error.petNotFound(pet.id)
        }
        guard let routine = try routineRecord(id: validPet.defaultRoutineID) else {
            throw LaundryDomain.Error.routineNotFound(validPet.defaultRoutineID)
        }
        guard routine.petID == validPet.id else {
            throw LaundryDomain.Error.routineDoesNotBelongToPet
        }

        return try transaction {
            // Cycle ownership and history counters are state-machine-managed;
            // callers can only update genuinely user-editable pet values.
            try record.applyUserEditableValues(from: validPet)
            return try record.domainValue()
        }
    }

    @discardableResult
    func updatePet(
        _ pet: LaundryDomain.Pet,
        routine: LaundryDomain.LaundryRoutine,
        at now: Date
    ) async throws -> LaundryDomain.Pet {
        let validPet = try validated(pet)
        let validRoutine = try routine.validated()
        guard validPet.defaultRoutineID == validRoutine.id else {
            throw LaundryDomain.Error.invariantViolation(
                "The supplied routine must be the pet's default"
            )
        }
        guard let petRecord = try petRecord(id: validPet.id) else {
            throw LaundryDomain.Error.petNotFound(validPet.id)
        }

        let existingRoutine = try routineRecord(id: validRoutine.id)
        if let existingRoutine, existingRoutine.petID != validPet.id {
            throw LaundryDomain.Error.routineDoesNotBelongToPet
        }

        return try transaction {
            if let existingRoutine {
                try existingRoutine.apply(domain: validRoutine, now: now)
            } else {
                modelContext.insert(try RoutineRecord(
                    domain: validRoutine,
                    petID: validPet.id,
                    now: now
                ))
            }
            // Cycle ownership and history counters remain store-managed.
            try petRecord.applyUserEditableValues(from: validPet)
            return try petRecord.domainValue()
        }
    }

    func deletePet(id: UUID) async throws {
        try await ActiveCycleLeaseCoordinator.shared.acquire(petID: id)
        do {
            try Task.checkCancellation()
            try deletePetWithLease(id: id)
            await ActiveCycleLeaseCoordinator.shared.release(petID: id)
        } catch {
            await ActiveCycleLeaseCoordinator.shared.release(petID: id)
            throw error
        }
    }

    private func deletePetWithLease(id: UUID) throws {
        guard let pet = try petRecord(id: id) else {
            throw LaundryDomain.Error.petNotFound(id)
        }
        let domainPet = try validatedDomainPet(pet)
        guard domainPet.activeCycleID == nil else {
            throw LaundryDomain.Error.activeCycleMustEnd(petID: id)
        }

        try transaction {
            let targetID = id
            let routines = try modelContext.fetch(FetchDescriptor<RoutineRecord>(
                predicate: #Predicate { $0.petID == targetID }
            ))
            let cycles = try modelContext.fetch(FetchDescriptor<CycleRecord>(
                predicate: #Predicate { $0.petID == targetID }
            ))
            let events = try modelContext.fetch(FetchDescriptor<CycleEventRecord>(
                predicate: #Predicate { $0.petID == targetID }
            ))
            let leases = try modelContext.fetch(FetchDescriptor<ActiveCycleLeaseRecord>(
                predicate: #Predicate { $0.petID == targetID }
            ))
            events.forEach(modelContext.delete)
            leases.forEach(modelContext.delete)
            cycles.forEach(modelContext.delete)
            routines.forEach(modelContext.delete)
            modelContext.delete(pet)
        }
    }

    func deleteAllData() async throws {
        let petIDs = try modelContext.fetch(FetchDescriptor<PetRecord>())
            .map(\.id)
            .sorted { $0.uuidString < $1.uuidString }
        var acquiredPetIDs: [UUID] = []

        do {
            for petID in petIDs {
                try await ActiveCycleLeaseCoordinator.shared.acquire(petID: petID)
                acquiredPetIDs.append(petID)
            }
            try Task.checkCancellation()
            try deleteAllDataWithLeases()
            for petID in acquiredPetIDs {
                await ActiveCycleLeaseCoordinator.shared.release(petID: petID)
            }
        } catch {
            for petID in acquiredPetIDs {
                await ActiveCycleLeaseCoordinator.shared.release(petID: petID)
            }
            throw error
        }
    }

    private func deleteAllDataWithLeases() throws {
        try transaction {
            let events = try modelContext.fetch(FetchDescriptor<CycleEventRecord>())
            let leases = try modelContext.fetch(FetchDescriptor<ActiveCycleLeaseRecord>())
            let cycles = try modelContext.fetch(FetchDescriptor<CycleRecord>())
            let routines = try modelContext.fetch(FetchDescriptor<RoutineRecord>())
            let pets = try modelContext.fetch(FetchDescriptor<PetRecord>())

            events.forEach(modelContext.delete)
            leases.forEach(modelContext.delete)
            cycles.forEach(modelContext.delete)
            routines.forEach(modelContext.delete)
            pets.forEach(modelContext.delete)
        }
    }

    func fetchRoutines(petID: UUID) async throws -> [LaundryDomain.LaundryRoutine] {
        let targetID = petID
        let records = try modelContext.fetch(FetchDescriptor<RoutineRecord>(
            predicate: #Predicate { $0.petID == targetID }
        ))
        guard let pet = try petRecord(id: petID) else {
            guard records.isEmpty else {
                throw LaundryDomain.Error.invariantViolation("Routines reference a missing pet")
            }
            return []
        }
        _ = try validatedDomainPet(pet)
        return try records
            .sorted { $0.createdAt < $1.createdAt }
            .map { try $0.domainValue() }
    }

    func fetchRoutine(id: UUID) async throws -> LaundryDomain.LaundryRoutine? {
        try routineRecord(id: id)?.domainValue()
    }

    @discardableResult
    func saveRoutine(
        _ routine: LaundryDomain.LaundryRoutine,
        petID: UUID,
        makeDefault: Bool,
        at now: Date
    ) async throws -> LaundryDomain.LaundryRoutine {
        let validRoutine = try routine.validated()
        guard let pet = try petRecord(id: petID) else {
            throw LaundryDomain.Error.petNotFound(petID)
        }

        return try transaction {
            if let existing = try routineRecord(id: validRoutine.id) {
                guard existing.petID == petID else {
                    throw LaundryDomain.Error.routineDoesNotBelongToPet
                }
                try existing.apply(domain: validRoutine, now: now)
            } else {
                modelContext.insert(try RoutineRecord(
                    domain: validRoutine,
                    petID: petID,
                    now: now
                ))
            }
            if makeDefault {
                pet.defaultRoutineID = validRoutine.id
            }
            return validRoutine
        }
    }

    func fetchCycles(petID: UUID) async throws -> [LaundryDomain.LaundryCycle] {
        let targetID = petID
        let records = try modelContext.fetch(FetchDescriptor<CycleRecord>(
            predicate: #Predicate { $0.petID == targetID }
        ))
        guard let pet = try petRecord(id: petID) else {
            guard records.isEmpty else {
                throw LaundryDomain.Error.invariantViolation("Cycles reference a missing pet")
            }
            return []
        }
        _ = try validatedDomainPet(pet)
        return try records
            .map { try $0.domainValue() }
            .sorted { $0.startedAt > $1.startedAt }
    }

    func fetchCycle(id: UUID) async throws -> LaundryDomain.LaundryCycle? {
        guard let cycleRecord = try cycleRecord(id: id) else { return nil }
        guard let pet = try petRecord(id: cycleRecord.petID) else {
            throw LaundryDomain.Error.invariantViolation("Cycle references a missing pet")
        }
        let domainPet = try validatedDomainPet(pet)
        let cycle = try cycleRecord.domainValue()
        if cycle.status == .active, domainPet.activeCycleID != cycle.id {
            throw LaundryDomain.Error.invariantViolation("Pet and active cycle pointers disagree")
        }
        return cycle
    }

    func fetchActiveCycles() async throws -> [LaundryDomain.LaundryCycle] {
        let active = LaundryDomain.CycleStatus.active.rawValue
        let records = try modelContext.fetch(FetchDescriptor<CycleRecord>(
            predicate: #Predicate { $0.statusRawValue == active }
        ))
        return try records
            .map { record in
                guard let pet = try petRecord(id: record.petID) else {
                    throw LaundryDomain.Error.invariantViolation("Active cycle references a missing pet")
                }
                let domainPet = try validatedDomainPet(pet)
                guard domainPet.activeCycleID == record.id else {
                    throw LaundryDomain.Error.invariantViolation("Pet and active cycle pointers disagree")
                }
                return try record.domainValue()
            }
            .sorted { $0.startedAt < $1.startedAt }
    }

    func fetchActiveCycle(petID: UUID) async throws -> LaundryDomain.LaundryCycle? {
        let active = try activeCycleRecord(petID: petID)
        guard let pet = try petRecord(id: petID) else {
            guard active == nil else {
                throw LaundryDomain.Error.invariantViolation("Active cycle references a missing pet")
            }
            return nil
        }
        let domainPet = try validatedDomainPet(pet)
        guard let active else {
            guard domainPet.activeCycleID == nil else {
                throw LaundryDomain.Error.invariantViolation("Pet references a missing active cycle")
            }
            return nil
        }
        guard domainPet.activeCycleID == active.id else {
            throw LaundryDomain.Error.invariantViolation("Pet and active cycle pointers disagree")
        }
        return try active.domainValue()
    }

    func startCycle(
        petID: UUID,
        routineID: UUID,
        at now: Date
    ) async throws -> LaundryDomain.CycleTransition {
        try await ActiveCycleLeaseCoordinator.shared.acquire(petID: petID)
        do {
            try Task.checkCancellation()
            let transition = try startCycleWithLease(
                petID: petID,
                routineID: routineID,
                at: now
            )
            await ActiveCycleLeaseCoordinator.shared.release(petID: petID)
            return transition
        } catch {
            await ActiveCycleLeaseCoordinator.shared.release(petID: petID)
            throw error
        }
    }

    private func startCycleWithLease(
        petID: UUID,
        routineID: UUID,
        at now: Date
    ) throws -> LaundryDomain.CycleTransition {
        guard let pet = try petRecord(id: petID) else {
            throw LaundryDomain.Error.petNotFound(petID)
        }
        _ = try validatedDomainPet(pet)
        guard let routineRecord = try routineRecord(id: routineID) else {
            throw LaundryDomain.Error.routineNotFound(routineID)
        }
        guard routineRecord.petID == petID else {
            throw LaundryDomain.Error.routineDoesNotBelongToPet
        }
        guard pet.activeCycleID == nil,
              try activeCycleRecord(petID: petID) == nil,
              try activeCycleLeaseRecord(petID: petID) == nil else {
            throw LaundryDomain.Error.cycleAlreadyActive(petID: petID)
        }

        let transition = try stateMachine.startAndBeginTimedStep(
            petID: petID,
            routine: routineRecord.domainValue(),
            now: now
        )
        return try transaction {
            modelContext.insert(try CycleRecord(domain: transition.after))
            modelContext.insert(ActiveCycleLeaseRecord(
                petID: petID,
                cycleID: transition.after.id,
                createdAt: now
            ))
            transition.events
                .map(CycleEventRecord.init(domain:))
                .forEach(modelContext.insert)
            pet.activeCycleID = transition.after.id
            return transition
        }
    }

    func apply(
        _ command: LaundryDomain.CycleCommand,
        to cycleID: UUID,
        expectedRevision: Int?,
        at now: Date
    ) async throws -> LaundryDomain.CycleTransition {
        guard let record = try cycleRecord(id: cycleID) else {
            throw LaundryDomain.Error.cycleNotFound(cycleID)
        }
        let cycle = try record.domainValue()
        guard let pet = try petRecord(id: cycle.petID) else {
            throw LaundryDomain.Error.invariantViolation("Cycle references a missing pet")
        }
        let domainPet = try validatedDomainPet(pet)
        guard domainPet.activeCycleID == cycle.id || cycle.status != .active else {
            throw LaundryDomain.Error.invariantViolation("Pet and active cycle pointers disagree")
        }
        if let expectedRevision, cycle.revision != expectedRevision {
            throw LaundryDomain.Error.staleCycleRevision(
                expected: expectedRevision,
                actual: cycle.revision
            )
        }
        let transition = try stateMachine.apply(command, to: cycle, now: now)
        guard transition.didChange else { return transition }

        return try transaction {
            try persist(transition, in: record)
            return transition
        }
    }

    func reconcileActiveCycles(
        at now: Date
    ) async throws -> [LaundryDomain.CycleTransition] {
        let active = LaundryDomain.CycleStatus.active.rawValue
        let records = try modelContext.fetch(FetchDescriptor<CycleRecord>(
            predicate: #Predicate { $0.statusRawValue == active }
        ))

        return try transaction {
            var changed: [LaundryDomain.CycleTransition] = []
            for record in records {
                guard let pet = try petRecord(id: record.petID) else {
                    throw LaundryDomain.Error.invariantViolation("Active cycle references a missing pet")
                }
                let domainPet = try validatedDomainPet(pet)
                guard domainPet.activeCycleID == record.id else {
                    throw LaundryDomain.Error.invariantViolation("Pet and active cycle pointers disagree")
                }
                let transition = try stateMachine.apply(
                    .timerElapsed,
                    to: record.domainValue(),
                    now: now
                )
                guard transition.didChange else { continue }
                try persist(transition, in: record)
                changed.append(transition)
            }
            return changed
        }
    }

    func fetchEvents(cycleID: UUID) async throws -> [LaundryDomain.CycleEvent] {
        let targetID = cycleID
        guard let cycleRecord = try cycleRecord(id: cycleID) else {
            throw LaundryDomain.Error.cycleNotFound(cycleID)
        }
        let cycle = try cycleRecord.domainValue()
        let events = try modelContext.fetch(FetchDescriptor<CycleEventRecord>(
            predicate: #Predicate { $0.cycleID == targetID }
        ))
        .map { try $0.domainValue() }
        .sorted {
            $0.sequence < $1.sequence
        }
        for (offset, event) in events.enumerated() where event.sequence != offset + 1 {
            throw LaundryDomain.Error.invariantViolation("Cycle event history is not contiguous")
        }
        guard zip(events, events.dropFirst()).allSatisfy({ pair in
            pair.0.occurredAt <= pair.1.occurredAt
        }) else {
            throw LaundryDomain.Error.invariantViolation(
                "Cycle event timestamps are not monotonic"
            )
        }
        guard events.allSatisfy({ $0.cycleID == cycle.id && $0.petID == cycle.petID }) else {
            throw LaundryDomain.Error.invariantViolation("Cycle event ownership is inconsistent")
        }
        guard events.last?.sequence == cycle.lastEventSequence else {
            throw LaundryDomain.Error.invariantViolation("Cycle aggregate and event history disagree")
        }
        return events
    }

    func historySummary(petID: UUID) async throws -> LaundryDomain.HistorySummary {
        guard let pet = try petRecord(id: petID)?.domainValue() else {
            throw LaundryDomain.Error.petNotFound(petID)
        }
        let cycles = try await fetchCycles(petID: petID)
        return LaundryDomain.HistorySummary.calculate(pet: pet, cycles: cycles)
    }

    private func persist(
        _ transition: LaundryDomain.CycleTransition,
        in record: CycleRecord
    ) throws {
        try record.apply(domain: transition.after)
        transition.events
            .map(CycleEventRecord.init(domain:))
            .forEach(modelContext.insert)

        guard transition.after.status != .active else { return }
        guard let pet = try petRecord(id: transition.after.petID) else {
            throw LaundryDomain.Error.petNotFound(transition.after.petID)
        }
        guard pet.activeCycleID == transition.after.id else {
            throw LaundryDomain.Error.invariantViolation("Pet and cycle activity markers disagree")
        }
        guard let lease = try activeCycleLeaseRecord(petID: transition.after.petID),
              lease.cycleID == transition.after.id else {
            throw LaundryDomain.Error.invariantViolation("Active cycle lease is missing or mismatched")
        }
        modelContext.delete(lease)
        pet.activeCycleID = nil

        if transition.after.status == .completed,
           let completedAt = transition.after.completedAt {
            pet.lastCompletedAt = completedAt
            pet.careAnchorDate = completedAt
            pet.completedCycleCount += 1
            pet.currentStreak += 1
            pet.longestStreak = max(pet.longestStreak, pet.currentStreak)
        } else if transition.after.status == .cancelled {
            pet.currentStreak = 0
        }
    }

    private func validated(_ pet: LaundryDomain.Pet) throws -> LaundryDomain.Pet {
        try LaundryDomain.Pet(
            id: pet.id,
            name: pet.name,
            createdAt: pet.createdAt,
            careAnchorDate: pet.careAnchorDate,
            responsibility: pet.responsibility,
            characterID: pet.characterID,
            defaultRoutineID: pet.defaultRoutineID,
            activeCycleID: pet.activeCycleID,
            lastCompletedAt: pet.lastCompletedAt,
            completedCycleCount: pet.completedCycleCount,
            currentStreak: pet.currentStreak,
            longestStreak: pet.longestStreak
        )
    }

    private func validatedDomainPet(_ record: PetRecord) throws -> LaundryDomain.Pet {
        let pet = try record.domainValue()
        guard let routine = try routineRecord(id: pet.defaultRoutineID) else {
            throw LaundryDomain.Error.invariantViolation("Pet references a missing default routine")
        }
        guard routine.petID == pet.id else {
            throw LaundryDomain.Error.invariantViolation("Default routine belongs to a different pet")
        }

        let active = try activeCycleRecord(petID: pet.id)
        let lease = try activeCycleLeaseRecord(petID: pet.id)
        switch (pet.activeCycleID, active, lease) {
        case (nil, nil, nil):
            break
        case let (expectedID?, record?, lease?)
            where expectedID == record.id && expectedID == lease.cycleID:
            _ = try record.domainValue()
        default:
            throw LaundryDomain.Error.invariantViolation(
                "Pet, active cycle, and lease pointers disagree"
            )
        }
        return pet
    }

    private func petRecord(id: UUID) throws -> PetRecord? {
        let targetID = id
        var descriptor = FetchDescriptor<PetRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }

    private func routineRecord(id: UUID) throws -> RoutineRecord? {
        let targetID = id
        var descriptor = FetchDescriptor<RoutineRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }

    private func cycleRecord(id: UUID) throws -> CycleRecord? {
        let targetID = id
        var descriptor = FetchDescriptor<CycleRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }

    private func activeCycleRecord(petID: UUID) throws -> CycleRecord? {
        let targetID = petID
        let active = LaundryDomain.CycleStatus.active.rawValue
        var descriptor = FetchDescriptor<CycleRecord>(
            predicate: #Predicate {
                $0.petID == targetID && $0.statusRawValue == active
            }
        )
        descriptor.fetchLimit = 2
        let records = try modelContext.fetch(descriptor)
        guard records.count <= 1 else {
            throw LaundryDomain.Error.invariantViolation("A pet has more than one active cycle")
        }
        return records.first
    }

    private func activeCycleLeaseRecord(petID: UUID) throws -> ActiveCycleLeaseRecord? {
        let targetID = petID
        var descriptor = FetchDescriptor<ActiveCycleLeaseRecord>(
            predicate: #Predicate { $0.petID == targetID }
        )
        descriptor.fetchLimit = 2
        let records = try modelContext.fetch(descriptor)
        guard records.count <= 1 else {
            throw LaundryDomain.Error.invariantViolation("A pet has more than one active-cycle lease")
        }
        return records.first
    }

    private func transaction<Value>(_ operation: () throws -> Value) throws -> Value {
        do {
            let value = try operation()
            #if DEBUG
            if let injectedTransactionFailure {
                self.injectedTransactionFailure = nil
                throw injectedTransactionFailure
            }
            #endif
            try modelContext.save()
            return value
        } catch {
            modelContext.rollback()
            throw error
        }
    }
}
