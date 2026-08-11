import Foundation
import SwiftData
import Testing
@testable import LaundryPets

@MainActor
@Suite("SwiftData laundry store")
struct SwiftDataLaundryStoreTests {
    private let startDate = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("Versioned schema creates an in-memory container")
    func containerCreation() throws {
        let container = try ModelContainerFactory.makeInMemory()
        #expect(container.configurations.first?.isStoredInMemoryOnly == true)
        #expect(LaundryPetsSchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
        #expect(LaundryPetsMigrationPlan.schemas.count == 1)
    }

    @Test("Pet and routine CRUD returns value snapshots")
    func petAndRoutineCRUD() async throws {
        let store = try makeStore()
        let fixture = try makeFixture(name: "Towels")
        let created = try await store.createPet(fixture.pet, routine: fixture.routine)
        #expect(created == fixture.pet)
        #expect(try await store.fetchPets() == [fixture.pet])

        let customStep = try LaundryDomain.RoutineStep(
            kind: .custom("Sort into closet"),
            behavior: .manual
        )
        let custom = try LaundryDomain.LaundryRoutine(
            name: "Quick care",
            steps: [customStep],
            recurrence: .everyDays(5)
        )
        try await store.saveRoutine(
            custom,
            petID: fixture.pet.id,
            makeDefault: true,
            at: startDate.addingTimeInterval(1)
        )

        var editedPet = try #require(try await store.fetchPet(id: fixture.pet.id))
        #expect(editedPet.defaultRoutineID == custom.id)
        editedPet.name = "Fresh Towels"
        let updated = try await store.updatePet(editedPet)
        #expect(updated.name == "Fresh Towels")
        #expect(try await store.fetchRoutines(petID: fixture.pet.id).count == 2)

        try await store.deletePet(id: fixture.pet.id)
        #expect(try await store.fetchPets().isEmpty)
        #expect(try await store.fetchCycles(petID: fixture.pet.id).isEmpty)
        #expect(try await store.fetchRoutines(petID: fixture.pet.id).isEmpty)
    }

    @Test("Pet and default-routine edits commit together or not at all")
    func atomicPetAndRoutineUpdate() async throws {
        let store = try makeStore()
        let fixture = try makeFixture(name: "Towels")
        try await store.createPet(fixture.pet, routine: fixture.routine)

        var editedPet = fixture.pet
        editedPet.name = "Bath towels"
        var editedRoutine = fixture.routine
        editedRoutine.name = "Sunday reset"
        editedRoutine.recurrence = .everyDays(5)

        let updated = try await store.updatePet(
            editedPet,
            routine: editedRoutine,
            at: startDate.addingTimeInterval(1)
        )
        #expect(updated.name == "Bath towels")
        #expect(try await store.fetchRoutine(id: editedRoutine.id)?.name == "Sunday reset")

        var rejectedPet = updated
        rejectedPet.name = "Must not persist"
        var invalidRoutine = editedRoutine
        invalidRoutine.name = "Must not persist"
        invalidRoutine.steps = []

        await #expect(throws: LaundryDomain.Error.emptyRoutine) {
            _ = try await store.updatePet(
                rejectedPet,
                routine: invalidRoutine,
                at: startDate.addingTimeInterval(2)
            )
        }
        #expect(try await store.fetchPet(id: fixture.pet.id)?.name == "Bath towels")
        #expect(try await store.fetchRoutine(id: editedRoutine.id)?.name == "Sunday reset")
    }

    @Test("Injected save faults roll back compound update, start, and delete-all")
    func compoundTransactionFaultRollback() async throws {
        let injected = LaundryDomain.Error.invariantViolation(
            "Injected transaction failure"
        )

        let updateStore = try makeStore()
        let updateFixture = try makeFixture(name: "Original towels")
        try await updateStore.createPet(updateFixture.pet, routine: updateFixture.routine)
        var editedPet = updateFixture.pet
        editedPet.name = "Unsaved towels"
        var editedRoutine = updateFixture.routine
        editedRoutine.name = "Unsaved routine"
        await updateStore.failNextTransactionForTesting(with: injected)
        await #expect(throws: injected) {
            _ = try await updateStore.updatePet(
                editedPet,
                routine: editedRoutine,
                at: startDate.addingTimeInterval(1)
            )
        }
        #expect(try await updateStore.fetchPet(id: updateFixture.pet.id)?.name == "Original towels")
        #expect(try await updateStore.fetchRoutine(id: updateFixture.routine.id)?.name == "Wash & Dry")

        let startStore = try makeStore()
        let startFixture = try makeFixture(name: "Start-safe sheets")
        try await startStore.createPet(startFixture.pet, routine: startFixture.routine)
        await startStore.failNextTransactionForTesting(with: injected)
        await #expect(throws: injected) {
            _ = try await startStore.startCycle(
                petID: startFixture.pet.id,
                routineID: startFixture.routine.id,
                at: startDate
            )
        }
        #expect(try await startStore.fetchActiveCycle(petID: startFixture.pet.id) == nil)
        #expect(try await startStore.fetchCycles(petID: startFixture.pet.id).isEmpty)
        #expect(try await startStore.fetchPet(id: startFixture.pet.id)?.activeCycleID == nil)
        _ = try await startStore.startCycle(
            petID: startFixture.pet.id,
            routineID: startFixture.routine.id,
            at: startDate
        )

        let deleteStore = try makeStore()
        let deleteFixture = try makeFixture(name: "Delete-safe delicates")
        try await deleteStore.createPet(deleteFixture.pet, routine: deleteFixture.routine)
        await deleteStore.failNextTransactionForTesting(with: injected)
        await #expect(throws: injected) {
            try await deleteStore.deleteAllData()
        }
        #expect(try await deleteStore.fetchPet(id: deleteFixture.pet.id) != nil)
        #expect(try await deleteStore.fetchRoutine(id: deleteFixture.routine.id) != nil)
    }

    @Test("Delete all removes every aggregate in one store operation")
    func atomicDeleteAll() async throws {
        let store = try makeStore()
        let towels = try makeFixture(name: "Towels")
        let sheets = try makeFixture(name: "Sheets")
        try await store.createPet(towels.pet, routine: towels.routine)
        try await store.createPet(sheets.pet, routine: sheets.routine)
        let active = try await store.startCycle(
            petID: towels.pet.id,
            routineID: towels.routine.id,
            at: startDate
        )

        try await store.deleteAllData()

        #expect(try await store.fetchPets().isEmpty)
        #expect(try await store.fetchActiveCycles().isEmpty)
        #expect(try await store.fetchCycle(id: active.after.id) == nil)
        #expect(try await store.fetchRoutine(id: towels.routine.id) == nil)
        #expect(try await store.fetchRoutine(id: sheets.routine.id) == nil)
    }

    @Test("Starting a one-step manual routine leaves it ready and incomplete")
    func manualFirstStepRemainsReady() async throws {
        let store = try makeStore()
        let step = try LaundryDomain.RoutineStep(
            kind: .custom("Fold and shelve"),
            behavior: .manual
        )
        let routine = try LaundryDomain.LaundryRoutine(
            name: "Quick fold",
            steps: [step],
            recurrence: .everyDays(7)
        )
        let pet = try LaundryDomain.Pet(
            name: "Tea towels",
            createdAt: startDate,
            defaultRoutineID: routine.id
        )
        try await store.createPet(pet, routine: routine)

        let started = try await store.startCycle(
            petID: pet.id,
            routineID: routine.id,
            at: startDate
        )

        #expect(started.after.status == .active)
        #expect(started.after.phase == .ready(stepIndex: 0))
        #expect(started.events.map(\.kind) == [.cycleStarted, .stepReady])
        #expect(try await store.fetchPet(id: pet.id)?.completedCycleCount == 0)
        #expect(try await store.fetchActiveCycle(petID: pet.id)?.id == started.after.id)

        let timedStep = try LaundryDomain.RoutineStep(
            kind: .dry,
            behavior: .timed(duration: 30)
        )
        let multiStepRoutine = try LaundryDomain.LaundryRoutine(
            name: "Fold then dry",
            steps: [step, timedStep],
            recurrence: .everyDays(7)
        )
        let secondPet = try LaundryDomain.Pet(
            name: "Napkins",
            createdAt: startDate,
            defaultRoutineID: multiStepRoutine.id
        )
        try await store.createPet(secondPet, routine: multiStepRoutine)
        let multiStepStart = try await store.startCycle(
            petID: secondPet.id,
            routineID: multiStepRoutine.id,
            at: startDate
        )
        #expect(multiStepStart.after.phase == .ready(stepIndex: 0))
        #expect(multiStepStart.events.map(\.kind) == [.cycleStarted, .stepReady])
    }

    @Test("Starting twice is rejected atomically")
    func oneActiveCyclePerPet() async throws {
        let store = try makeStore()
        let fixture = try makeFixture(name: "Sheets")
        try await store.createPet(fixture.pet, routine: fixture.routine)

        let first = try await store.startCycle(
            petID: fixture.pet.id,
            routineID: fixture.routine.id,
            at: startDate
        )

        do {
            _ = try await store.startCycle(
                petID: fixture.pet.id,
                routineID: fixture.routine.id,
                at: startDate.addingTimeInterval(1)
            )
            Issue.record("A second active cycle should have been rejected")
        } catch let error as LaundryDomain.Error {
            #expect(error == .cycleAlreadyActive(petID: fixture.pet.id))
        }

        let cycles = try await store.fetchCycles(petID: fixture.pet.id)
        #expect(cycles.map(\.id) == [first.after.id])
        let events = try await store.fetchEvents(cycleID: first.after.id)
        #expect(events.count == 3)
        #expect(events.map(\.sequence) == [1, 2, 3])
        #expect(first.after.phase == .timing(
            stepIndex: 0,
            startedAt: startDate,
            deadline: startDate.addingTimeInterval(60)
        ))
        #expect(try await store.fetchPet(id: fixture.pet.id)?.activeCycleID == first.after.id)
    }

    @Test("Concurrent store contexts cannot start two cycles for one pet")
    func oneActiveCycleAcrossStoreContexts() async throws {
        let container = try ModelContainerFactory.makeInMemory()
        let firstStore = SwiftDataLaundryStore(modelContainer: container)
        let secondStore = SwiftDataLaundryStore(modelContainer: container)
        let fixture = try makeFixture(name: "Shared towels")
        try await firstStore.createPet(fixture.pet, routine: fixture.routine)

        async let first = startOutcome(
            store: firstStore,
            petID: fixture.pet.id,
            routineID: fixture.routine.id
        )
        async let second = startOutcome(
            store: secondStore,
            petID: fixture.pet.id,
            routineID: fixture.routine.id
        )
        let outcomes = await [first, second]

        #expect(outcomes.filter(\.didStart).count == 1)
        #expect(outcomes.filter { $0.error == .cycleAlreadyActive(petID: fixture.pet.id) }.count == 1)
        #expect(try await firstStore.fetchCycles(petID: fixture.pet.id).count == 1)
        #expect(try await secondStore.fetchActiveCycle(petID: fixture.pet.id) != nil)
    }

    @Test("Deleting and starting across contexts cannot orphan an active cycle")
    func deleteStartRaceAcrossStoreContexts() async throws {
        let container = try ModelContainerFactory.makeInMemory()
        let firstStore = SwiftDataLaundryStore(modelContainer: container)
        let secondStore = SwiftDataLaundryStore(modelContainer: container)
        let fixture = try makeFixture(name: "Race-safe towels")
        try await firstStore.createPet(fixture.pet, routine: fixture.routine)

        async let start = startOutcome(
            store: firstStore,
            petID: fixture.pet.id,
            routineID: fixture.routine.id
        )
        async let deletion = deleteOutcome(store: secondStore, petID: fixture.pet.id)
        let (startResult, deleteResult) = await (start, deletion)

        if startResult.didStart {
            #expect(deleteResult.error == .activeCycleMustEnd(petID: fixture.pet.id))
            #expect(try await firstStore.fetchPet(id: fixture.pet.id) != nil)
            #expect(try await firstStore.fetchActiveCycle(petID: fixture.pet.id) != nil)
        } else {
            #expect(startResult.error == .petNotFound(fixture.pet.id))
            #expect(deleteResult.didDelete)
            #expect(try await firstStore.fetchPet(id: fixture.pet.id) == nil)
            #expect(try await firstStore.fetchActiveCycle(petID: fixture.pet.id) == nil)
        }
    }

    @Test("Normal deletion refuses to cascade an active cycle")
    func activeCycleBlocksPetDeletion() async throws {
        let store = try makeStore()
        let fixture = try makeFixture(name: "Protected towels")
        try await store.createPet(fixture.pet, routine: fixture.routine)
        let active = try await store.startCycle(
            petID: fixture.pet.id,
            routineID: fixture.routine.id,
            at: startDate
        )

        await #expect(throws: LaundryDomain.Error.activeCycleMustEnd(petID: fixture.pet.id)) {
            try await store.deletePet(id: fixture.pet.id)
        }

        #expect(try await store.fetchPet(id: fixture.pet.id) != nil)
        #expect(try await store.fetchActiveCycle(petID: fixture.pet.id)?.id == active.after.id)
        #expect(try await store.fetchEvents(cycleID: active.after.id).count == 3)
    }
}

extension SwiftDataLaundryStoreTests {
    @Test("Cancelling a queued start never persists a cycle")
    func cancelledQueuedStart() async throws {
        let store = try makeStore()
        let fixture = try makeFixture(name: "Cancelled towels")
        try await store.createPet(fixture.pet, routine: fixture.routine)

        let coordinator = ActiveCycleLeaseCoordinator.shared
        try await coordinator.acquire(petID: fixture.pet.id)
        let request = Task {
            try await store.startCycle(
                petID: fixture.pet.id,
                routineID: fixture.routine.id,
                at: startDate
            )
        }

        while await coordinator.queuedRequestCount(petID: fixture.pet.id) == 0 {
            await Task.yield()
        }
        request.cancel()
        await coordinator.release(petID: fixture.pet.id)

        do {
            _ = try await request.value
            Issue.record("A cancelled queued request must not start a cycle")
        } catch is CancellationError {
            // Expected.
        } catch {
            Issue.record("Unexpected cancellation error: \(error)")
        }

        #expect(try await store.fetchCycles(petID: fixture.pet.id).isEmpty)
        #expect(try await store.fetchActiveCycle(petID: fixture.pet.id) == nil)
    }

    @Test("Different pets can run cycles simultaneously")
    func simultaneousPets() async throws {
        let store = try makeStore()
        let towels = try makeFixture(name: "Towels")
        let sheets = try makeFixture(name: "Sheets")
        try await store.createPet(towels.pet, routine: towels.routine)
        try await store.createPet(sheets.pet, routine: sheets.routine)

        let towelCycle = try await store.startCycle(
            petID: towels.pet.id,
            routineID: towels.routine.id,
            at: startDate
        )
        let sheetCycle = try await store.startCycle(
            petID: sheets.pet.id,
            routineID: sheets.routine.id,
            at: startDate
        )

        let active = try await store.fetchActiveCycles()
        #expect(Set(active.map(\.id)) == Set([towelCycle.after.id, sheetCycle.after.id]))
    }

    @Test("Clock rollback does not block cancellation or another pet's deadline")
    func clockRollbackAcrossPets() async throws {
        let store = try makeStore()
        let future = try makeFixture(name: "Future clock", washDuration: 60)
        let due = try makeFixture(name: "Due now", washDuration: 60)
        try await store.createPet(future.pet, routine: future.routine)
        try await store.createPet(due.pet, routine: due.routine)

        let futureCycle = try await store.startCycle(
            petID: future.pet.id,
            routineID: future.routine.id,
            at: startDate
        )
        let dueCycle = try await store.startCycle(
            petID: due.pet.id,
            routineID: due.routine.id,
            at: startDate
        )
        let futureUpdate = startDate.addingTimeInterval(100)
        let extended = try await store.apply(
            .addTime(30),
            to: futureCycle.after.id,
            at: futureUpdate
        )
        #expect(extended.after.updatedAt == futureUpdate)
        #expect(extended.after.deadline == startDate.addingTimeInterval(130))

        // The wall clock moves behind one aggregate's updatedAt, but it is
        // still past the other pet's deadline.
        let rolledBackWallTime = startDate.addingTimeInterval(70)
        let reconciled = try await store.reconcileActiveCycles(at: rolledBackWallTime)
        #expect(reconciled.map(\.after.id) == [dueCycle.after.id])
        #expect(reconciled.first?.after.phase == .awaitingAction(
            stepIndex: 0,
            readyAt: startDate.addingTimeInterval(60)
        ))
        #expect(try await store.fetchCycle(id: futureCycle.after.id)?.phase == extended.after.phase)

        let cancelled = try await store.apply(
            .cancel(reason: "Device time changed"),
            to: futureCycle.after.id,
            at: rolledBackWallTime
        )
        #expect(cancelled.after.status == .cancelled)
        #expect(cancelled.after.cancelledAt == futureUpdate)
        let events = try await store.fetchEvents(cycleID: futureCycle.after.id)
        #expect(zip(events, events.dropFirst()).allSatisfy { pair in
            pair.0.occurredAt <= pair.1.occurredAt
        })
    }

    @Test("Restoration reconciles an absolute deadline exactly once")
    func restorationAndIdempotence() async throws {
        let store = try makeStore()
        let fixture = try makeFixture(name: "Everyday", washDuration: 60)
        try await store.createPet(fixture.pet, routine: fixture.routine)
        let started = try await store.startCycle(
            petID: fixture.pet.id,
            routineID: fixture.routine.id,
            at: startDate
        )
        #expect(started.after.deadline == startDate.addingTimeInterval(60))

        let first = try await store.reconcileActiveCycles(
            at: startDate.addingTimeInterval(600)
        )
        let second = try await store.reconcileActiveCycles(
            at: startDate.addingTimeInterval(601)
        )
        #expect(first.count == 1)
        #expect(second.isEmpty)
        #expect(try await store.fetchEvents(cycleID: started.after.id)
            .filter { $0.kind == .timerElapsed }.count == 1)
    }

    @Test("A stale notification revision cannot mutate a newer cycle")
    func staleRevisionIsRejectedAtomically() async throws {
        let store = try makeStore()
        let fixture = try makeFixture(name: "Towels")
        try await store.createPet(fixture.pet, routine: fixture.routine)
        let started = try await store.startCycle(
            petID: fixture.pet.id,
            routineID: fixture.routine.id,
            at: startDate
        )
        let timing = try await store.apply(
            .addTime(30),
            to: started.after.id,
            expectedRevision: started.after.revision,
            at: startDate.addingTimeInterval(1)
        )

        do {
            _ = try await store.apply(
                .cancel(reason: "Stale action"),
                to: timing.after.id,
                expectedRevision: started.after.revision,
                at: startDate.addingTimeInterval(1)
            )
            Issue.record("A stale revision should have been rejected")
        } catch let error as LaundryDomain.Error {
            #expect(error == .staleCycleRevision(
                expected: started.after.revision,
                actual: timing.after.revision
            ))
        }

        let persisted = try #require(try await store.fetchCycle(id: timing.after.id))
        #expect(persisted == timing.after)
    }

    @Test("Fractional transition timestamps round-trip without moving backward")
    func fractionalTimestampRoundTrip() async throws {
        let store = try makeStore()
        let fixture = try makeFixture(name: "Fractional timer")
        let fractionalDate = Date(
            timeIntervalSinceReferenceDate: 800_000_000.000_007_033
        )
        try await store.createPet(fixture.pet, routine: fixture.routine)
        let started = try await store.startCycle(
            petID: fixture.pet.id,
            routineID: fixture.routine.id,
            at: fractionalDate
        )
        let restored = try #require(try await store.fetchCycle(id: started.after.id))
        #expect(restored == started.after)
        #expect(restored.updatedAt == restored.phase?.timerStartedAt)
    }

    @Test("Date codec reads tagged reference dates and both legacy numeric formats")
    func dateCodecBackwardCompatibility() throws {
        let date = Date(
            timeIntervalSinceReferenceDate: 800_000_000.000_007_033
        )
        let taggedData = try PersistenceCodec.encode(date)
        let taggedJSON = try #require(
            JSONSerialization.jsonObject(with: taggedData) as? [String: Any]
        )
        #expect(taggedJSON["version"] as? Int == 1)
        #expect(
            taggedJSON["timeIntervalSinceReferenceDate"] as? Double
                == date.timeIntervalSinceReferenceDate
        )
        #expect(try PersistenceCodec.decode(Date.self, from: taggedData) == date)

        let epochSeconds = 1_700_000_000.25
        let secondsData = try JSONSerialization.data(
            withJSONObject: epochSeconds,
            options: [.fragmentsAllowed]
        )
        #expect(
            try PersistenceCodec.decode(Date.self, from: secondsData)
                == Date(timeIntervalSince1970: epochSeconds)
        )

        let epochMilliseconds = 1_700_000_000_250.0
        let millisecondsData = try JSONSerialization.data(
            withJSONObject: epochMilliseconds,
            options: [.fragmentsAllowed]
        )
        #expect(
            try PersistenceCodec.decode(Date.self, from: millisecondsData)
                == Date(timeIntervalSince1970: epochMilliseconds / 1_000)
        )
    }

    @Test("Add time, cancellation, and active marker persist together")
    func addTimeAndCancel() async throws {
        let store = try makeStore()
        let fixture = try makeFixture(name: "Delicates", washDuration: 60)
        try await store.createPet(fixture.pet, routine: fixture.routine)
        let started = try await store.startCycle(
            petID: fixture.pet.id,
            routineID: fixture.routine.id,
            at: startDate
        )
        let extended = try await store.apply(
            .addTime(30),
            to: started.after.id,
            at: startDate.addingTimeInterval(10)
        )
        #expect(extended.after.deadline == startDate.addingTimeInterval(90))

        let cancelled = try await store.apply(
            .cancel(reason: "Paused for today"),
            to: started.after.id,
            at: startDate.addingTimeInterval(20)
        )
        #expect(cancelled.after.status == .cancelled)
        #expect(try await store.fetchActiveCycle(petID: fixture.pet.id) == nil)
        #expect(try await store.fetchPet(id: fixture.pet.id)?.activeCycleID == nil)
    }

    @Test("Final completion updates history in the same save")
    func completionAndHistory() async throws {
        let store = try makeStore()
        let fixture = try makeFixture(
            name: "Gym Clothes",
            preset: .washDry,
            washDuration: 10,
            dryDuration: 10
        )
        try await store.createPet(fixture.pet, routine: fixture.routine)
        var cycle = try await store.startCycle(
            petID: fixture.pet.id,
            routineID: fixture.routine.id,
            at: startDate
        ).after
        cycle = try await finishTimedStep(store: store, cycle: cycle, at: startDate)
        cycle = try await finishTimedStep(
            store: store,
            cycle: cycle,
            at: startDate.addingTimeInterval(20)
        )

        #expect(cycle.status == .completed)
        let pet = try #require(try await store.fetchPet(id: fixture.pet.id))
        #expect(pet.activeCycleID == nil)
        #expect(pet.completedCycleCount == 1)
        #expect(pet.currentStreak == 1)
        #expect(pet.longestStreak == 1)
        let summary = try await store.historySummary(petID: pet.id)
        #expect(summary.totalCompleted == 1)
        #expect(summary.lastCompletedAt == cycle.completedAt)
    }

    @Test("A completed-load streak resets after a cycle ends early")
    func cancellationResetsCurrentStreak() async throws {
        let store = try makeStore()
        let fixture = try makeFixture(
            name: "Towels",
            preset: .washDry,
            washDuration: 10,
            dryDuration: 10
        )
        try await store.createPet(fixture.pet, routine: fixture.routine)

        var completed = try await store.startCycle(
            petID: fixture.pet.id,
            routineID: fixture.routine.id,
            at: startDate
        ).after
        completed = try await finishTimedStep(store: store, cycle: completed, at: startDate)
        completed = try await finishTimedStep(
            store: store,
            cycle: completed,
            at: startDate.addingTimeInterval(20)
        )
        #expect(completed.status == .completed)

        let nextStart = startDate.addingTimeInterval(30)
        let second = try await store.startCycle(
            petID: fixture.pet.id,
            routineID: fixture.routine.id,
            at: nextStart
        ).after
        _ = try await store.apply(
            .cancel(reason: "Ended early"),
            to: second.id,
            at: nextStart.addingTimeInterval(1)
        )

        let pet = try #require(try await store.fetchPet(id: fixture.pet.id))
        #expect(pet.currentStreak == 0)
        #expect(pet.longestStreak == 1)
        #expect(pet.completedCycleCount == 1)
    }

    @Test("Editing a routine never mutates a persisted cycle snapshot")
    func persistedSnapshotIsolation() async throws {
        let store = try makeStore()
        let fixture = try makeFixture(name: "Towels", washDuration: 25)
        try await store.createPet(fixture.pet, routine: fixture.routine)
        let started = try await store.startCycle(
            petID: fixture.pet.id,
            routineID: fixture.routine.id,
            at: startDate
        )

        var edited = fixture.routine
        edited.name = "Changed later"
        edited.steps = [try LaundryDomain.RoutineStep(kind: .putAway, behavior: .manual)]
        try await store.saveRoutine(
            edited,
            petID: fixture.pet.id,
            makeDefault: true,
            at: startDate.addingTimeInterval(1)
        )

        let restored = try #require(try await store.fetchCycle(id: started.after.id))
        #expect(restored.routineSnapshot.name == "Wash & Dry")
        #expect(restored.routineSnapshot.steps.map(\.kind) == [.wash, .dry])
        #expect(restored.deadline == startDate.addingTimeInterval(25))
    }

    private func makeStore() throws -> SwiftDataLaundryStore {
        return SwiftDataLaundryStore(modelContainer: try ModelContainerFactory.makeInMemory())
    }

    private struct StartOutcome: Sendable {
        let didStart: Bool
        let error: LaundryDomain.Error?
    }

    private struct DeleteOutcome: Sendable {
        let didDelete: Bool
        let error: LaundryDomain.Error?
    }

    private func startOutcome(
        store: SwiftDataLaundryStore,
        petID: UUID,
        routineID: UUID
    ) async -> StartOutcome {
        do {
            _ = try await store.startCycle(
                petID: petID,
                routineID: routineID,
                at: startDate
            )
            return StartOutcome(didStart: true, error: nil)
        } catch let error as LaundryDomain.Error {
            return StartOutcome(didStart: false, error: error)
        } catch {
            Issue.record("Unexpected start error: \(error)")
            return StartOutcome(didStart: false, error: nil)
        }
    }

    private func deleteOutcome(
        store: SwiftDataLaundryStore,
        petID: UUID
    ) async -> DeleteOutcome {
        do {
            try await store.deletePet(id: petID)
            return DeleteOutcome(didDelete: true, error: nil)
        } catch let error as LaundryDomain.Error {
            return DeleteOutcome(didDelete: false, error: error)
        } catch {
            Issue.record("Unexpected deletion error: \(error)")
            return DeleteOutcome(didDelete: false, error: nil)
        }
    }

    private func makeFixture(
        name: String,
        preset: LaundryDomain.RoutinePreset = .washDry,
        washDuration: TimeInterval = 60,
        dryDuration: TimeInterval = 60
    ) throws -> (pet: LaundryDomain.Pet, routine: LaundryDomain.LaundryRoutine) {
        let routine = try LaundryDomain.LaundryRoutine.preset(
            preset,
            washDuration: washDuration,
            dryDuration: dryDuration
        )
        let pet = try LaundryDomain.Pet(
            name: name,
            createdAt: startDate,
            defaultRoutineID: routine.id
        )
        return (pet, routine)
    }

    private func finishTimedStep(
        store: SwiftDataLaundryStore,
        cycle: LaundryDomain.LaundryCycle,
        at date: Date
    ) async throws -> LaundryDomain.LaundryCycle {
        let timing: LaundryDomain.LaundryCycle
        if case .timing? = cycle.phase {
            timing = cycle
        } else {
            timing = try await store.apply(.primaryAction, to: cycle.id, at: date).after
        }
        let deadline = try #require(timing.deadline)
        let changed = try await store.reconcileActiveCycles(at: deadline)
        let elapsed = try #require(changed.first?.after)
        return try await store.apply(.primaryAction, to: elapsed.id, at: deadline).after
    }
}
