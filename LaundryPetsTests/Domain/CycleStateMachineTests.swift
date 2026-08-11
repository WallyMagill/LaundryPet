import Foundation
import Testing
@testable import LaundryPets

@Suite("Cycle state machine")
struct CycleStateMachineTests {
    private let machine = LaundryDomain.CycleStateMachine()
    private let startDate = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("Timed stages require deadline reconciliation and explicit confirmation")
    func transitionTable() throws {
        let routine = try LaundryDomain.LaundryRoutine.preset(
            .washDryPutAway,
            washDuration: 60,
            dryDuration: 120
        )
        let started = try machine.start(petID: UUID(), routine: routine, now: startDate)
        #expect(started.after.phase == .ready(stepIndex: 0))
        #expect(started.after.deadline == nil)
        #expect(started.after.revision == 1)
        #expect(started.events.map(\.sequence) == [1, 2])

        let washing = try machine.apply(.primaryAction, to: started.after, now: startDate)
        #expect(washing.after.phase == .timing(
            stepIndex: 0,
            startedAt: startDate,
            deadline: startDate.addingTimeInterval(60)
        ))
        #expect(washing.after.revision == 2)
        #expect(washing.events.map(\.sequence) == [3])

        let early = try machine.apply(
            .timerElapsed,
            to: washing.after,
            now: startDate.addingTimeInterval(59)
        )
        #expect(!early.didChange)

        let elapsed = try machine.apply(
            .timerElapsed,
            to: washing.after,
            now: startDate.addingTimeInterval(600)
        )
        #expect(elapsed.after.phase == .awaitingAction(
            stepIndex: 0,
            readyAt: startDate.addingTimeInterval(60)
        ))
        #expect(elapsed.after.deadline == nil)

        let confirmed = try machine.apply(
            .primaryAction,
            to: elapsed.after,
            now: startDate.addingTimeInterval(601)
        )
        #expect(confirmed.after.phase == .ready(stepIndex: 1))
    }

    @Test("Atomic start begins timed first steps but leaves manual first steps ready")
    func atomicStartBehavior() throws {
        let timedRoutine = try LaundryDomain.LaundryRoutine.preset(
            .washDry,
            washDuration: 60,
            dryDuration: 120
        )
        let timed = try machine.startAndBeginTimedStep(
            petID: UUID(),
            routine: timedRoutine,
            now: startDate
        )
        #expect(timed.before == nil)
        #expect(timed.after.phase == .timing(
            stepIndex: 0,
            startedAt: startDate,
            deadline: startDate.addingTimeInterval(60)
        ))
        #expect(timed.after.revision == 2)
        #expect(timed.events.map(\.kind) == [.cycleStarted, .stepReady, .stepStarted])
        #expect(timed.events.map(\.sequence) == [1, 2, 3])

        let manualStep = try LaundryDomain.RoutineStep(
            kind: .custom("Fold"),
            behavior: .manual
        )
        let manualRoutine = try LaundryDomain.LaundryRoutine(
            name: "One quick thing",
            steps: [manualStep],
            recurrence: .everyDays(7)
        )
        let manual = try machine.startAndBeginTimedStep(
            petID: UUID(),
            routine: manualRoutine,
            now: startDate
        )
        #expect(manual.after.status == .active)
        #expect(manual.after.phase == .ready(stepIndex: 0))
        #expect(manual.after.revision == 1)
        #expect(manual.events.map(\.kind) == [.cycleStarted, .stepReady])
    }

    @Test("Deadline reconciliation is idempotent across restoration")
    func elapsedIsIdempotent() throws {
        let routine = try LaundryDomain.LaundryRoutine.preset(
            .washDry,
            washDuration: 30,
            dryDuration: 30
        )
        let ready = try machine.start(petID: UUID(), routine: routine, now: startDate).after
        let timing = try machine.apply(.primaryAction, to: ready, now: startDate).after
        let restored = try roundTrip(timing)

        let first = try machine.apply(
            .timerElapsed,
            to: restored,
            now: startDate.addingTimeInterval(300)
        )
        let replay = try machine.apply(
            .timerElapsed,
            to: first.after,
            now: startDate.addingTimeInterval(301)
        )

        #expect(first.didChange)
        #expect(first.events.map(\.kind) == [.timerElapsed])
        #expect(!replay.didChange)
        #expect(replay.events.isEmpty)
    }

    @Test("Adding time extends a running deadline and restarts an elapsed timer")
    func addTime() throws {
        let routine = try LaundryDomain.LaundryRoutine.preset(
            .washDry,
            washDuration: 60,
            dryDuration: 60
        )
        let ready = try machine.start(petID: UUID(), routine: routine, now: startDate).after
        let timing = try machine.apply(.primaryAction, to: ready, now: startDate).after
        let extended = try machine.apply(
            .addTime(30),
            to: timing,
            now: startDate.addingTimeInterval(10)
        )
        #expect(extended.after.deadline == startDate.addingTimeInterval(90))

        let elapsed = try machine.apply(
            .timerElapsed,
            to: extended.after,
            now: startDate.addingTimeInterval(100)
        ).after
        let restarted = try machine.apply(
            .addTime(45),
            to: elapsed,
            now: startDate.addingTimeInterval(100)
        )
        #expect(restarted.after.phase == .timing(
            stepIndex: 0,
            startedAt: startDate.addingTimeInterval(100),
            deadline: startDate.addingTimeInterval(145)
        ))
    }

    @Test("Cancellation is terminal and safely replayable")
    func cancellation() throws {
        let routine = try LaundryDomain.LaundryRoutine.preset(.washDry)
        let cycle = try machine.start(petID: UUID(), routine: routine, now: startDate).after
        let cancelled = try machine.apply(
            .cancel(reason: "Changed plans"),
            to: cycle,
            now: startDate.addingTimeInterval(1)
        )
        #expect(cancelled.after.status == .cancelled)
        #expect(cancelled.after.phase == nil)
        #expect(cancelled.after.cancelledAt == startDate.addingTimeInterval(1))

        let replay = try machine.apply(
            .cancel(reason: nil),
            to: cancelled.after,
            now: startDate.addingTimeInterval(2)
        )
        #expect(!replay.didChange)
    }

    @Test("The final user action completes the cycle")
    func finalCompletion() throws {
        let routine = try LaundryDomain.LaundryRoutine.preset(
            .washDryPutAway,
            washDuration: 10,
            dryDuration: 10
        )
        var cycle = try machine.start(petID: UUID(), routine: routine, now: startDate).after
        cycle = try finishTimedStep(cycle, at: startDate).after
        #expect(cycle.phase == .ready(stepIndex: 1))
        cycle = try finishTimedStep(cycle, at: startDate.addingTimeInterval(20)).after
        #expect(cycle.phase == .ready(stepIndex: 2))

        let completion = try machine.apply(
            .primaryAction,
            to: cycle,
            now: startDate.addingTimeInterval(40)
        )
        #expect(completion.after.status == .completed)
        #expect(completion.after.phase == nil)
        #expect(completion.after.completedAt == startDate.addingTimeInterval(40))
        #expect(completion.events.map(\.kind) == [.stepCompleted, .cycleCompleted])
        #expect(completion.events.map(\.sequence) == [11, 12])
    }

    @Test("A running cycle is isolated from later routine edits")
    func routineSnapshotIsolation() throws {
        var routine = try LaundryDomain.LaundryRoutine.preset(
            .washDry,
            washDuration: 20,
            dryDuration: 30
        )
        let cycle = try machine.start(petID: UUID(), routine: routine, now: startDate).after
        routine.steps = [try LaundryDomain.RoutineStep(kind: .putAway, behavior: .manual)]
        routine.name = "Edited"

        #expect(cycle.routineSnapshot.name == "Wash & Dry")
        #expect(cycle.routineSnapshot.steps.map(\.kind) == [.wash, .dry])
        let timing = try machine.apply(.primaryAction, to: cycle, now: startDate)
        #expect(timing.after.deadline == startDate.addingTimeInterval(20))
    }

    @Test("Invalid decoded snapshot shapes cannot become cycles")
    func invalidSnapshotIsRejected() throws {
        var routine = try LaundryDomain.LaundryRoutine.preset(.washDry)
        routine.steps = []
        #expect(throws: LaundryDomain.Error.emptyRoutine) {
            try LaundryDomain.LaundryCycle(
                petID: UUID(),
                routineSnapshot: LaundryDomain.RoutineSnapshot(routine: routine),
                status: .active,
                phase: .ready(stepIndex: 0),
                revision: 1,
                lastEventSequence: 1,
                startedAt: startDate,
                updatedAt: startDate
            )
        }
    }

    @Test("Clock rollback clamps persisted time without firing future deadlines")
    func clockRollbackPolicy() throws {
        let routine = try LaundryDomain.LaundryRoutine.preset(.washDry)
        let cycle = try machine.startAndBeginTimedStep(
            petID: UUID(),
            routine: routine,
            now: startDate
        ).after
        let rolledBack = startDate.addingTimeInterval(-3_600)

        let earlyReconciliation = try machine.apply(
            .timerElapsed,
            to: cycle,
            now: rolledBack
        )
        #expect(!earlyReconciliation.didChange)

        let cancelled = try machine.apply(
            .cancel(reason: "Clock changed"),
            to: cycle,
            now: rolledBack
        )
        #expect(cancelled.after.status == .cancelled)
        #expect(cancelled.after.updatedAt == cycle.updatedAt)
        #expect(cancelled.after.cancelledAt == cycle.updatedAt)
        #expect(cancelled.events.first?.occurredAt == cycle.updatedAt)

        let manualStep = try LaundryDomain.RoutineStep(kind: .putAway, behavior: .manual)
        let manualRoutine = try LaundryDomain.LaundryRoutine(
            name: "Put away",
            steps: [manualStep],
            recurrence: .everyDays(7)
        )
        let manual = try machine.start(
            petID: UUID(),
            routine: manualRoutine,
            now: startDate
        ).after
        let completed = try machine.apply(
            .primaryAction,
            to: manual,
            now: rolledBack
        )
        #expect(completed.after.completedAt == startDate)
        #expect(completed.events.allSatisfy { $0.occurredAt == startDate })

        let firstStep = try LaundryDomain.RoutineStep(
            kind: .putAway,
            behavior: .manual
        )
        let timedStep = try LaundryDomain.RoutineStep(
            kind: .dry,
            behavior: .timed(duration: 30)
        )
        let mixedRoutine = try LaundryDomain.LaundryRoutine(
            name: "Fold then dry",
            steps: [firstStep, timedStep],
            recurrence: .everyDays(7)
        )
        var mixed = try machine.start(
            petID: UUID(),
            routine: mixedRoutine,
            now: startDate
        ).after
        mixed = try machine.apply(
            .primaryAction,
            to: mixed,
            now: startDate.addingTimeInterval(100)
        ).after
        let timerWallStart = startDate.addingTimeInterval(50)
        let timingAfterRollback = try machine.apply(
            .primaryAction,
            to: mixed,
            now: timerWallStart
        ).after
        #expect(timingAfterRollback.updatedAt == startDate.addingTimeInterval(100))
        #expect(timingAfterRollback.phase == .timing(
            stepIndex: 1,
            startedAt: timerWallStart,
            deadline: timerWallStart.addingTimeInterval(30)
        ))
        let beforeDeadline = try machine.apply(
            .timerElapsed,
            to: timingAfterRollback,
            now: timerWallStart.addingTimeInterval(29)
        )
        let atDeadline = try machine.apply(
            .timerElapsed,
            to: timingAfterRollback,
            now: timerWallStart.addingTimeInterval(30)
        )
        #expect(!beforeDeadline.didChange)
        #expect(atDeadline.didChange)
    }

    @Test("Malformed aggregates still reject internally non-monotonic time")
    func malformedAggregateTimeIsRejected() throws {
        let routine = try LaundryDomain.LaundryRoutine.preset(.washDry)
        let cycle = try machine.start(petID: UUID(), routine: routine, now: startDate).after

        #expect(throws: LaundryDomain.Error.nonMonotonicTime) {
            try LaundryDomain.LaundryCycle(
                petID: cycle.petID,
                routineSnapshot: cycle.routineSnapshot,
                status: .active,
                phase: .timing(
                    stepIndex: 0,
                    startedAt: startDate.addingTimeInterval(2),
                    deadline: startDate.addingTimeInterval(3)
                ),
                revision: 2,
                lastEventSequence: 3,
                startedAt: startDate,
                updatedAt: startDate.addingTimeInterval(1)
            )
        }
    }

    private func finishTimedStep(
        _ cycle: LaundryDomain.LaundryCycle,
        at date: Date
    ) throws -> LaundryDomain.CycleTransition {
        let timing = try machine.apply(.primaryAction, to: cycle, now: date).after
        let deadline = try #require(timing.deadline)
        let elapsed = try machine.apply(.timerElapsed, to: timing, now: deadline).after
        return try machine.apply(.primaryAction, to: elapsed, now: deadline)
    }

    private func roundTrip(
        _ cycle: LaundryDomain.LaundryCycle
    ) throws -> LaundryDomain.LaundryCycle {
        let data = try JSONEncoder().encode(cycle)
        return try JSONDecoder().decode(LaundryDomain.LaundryCycle.self, from: data)
    }
}
