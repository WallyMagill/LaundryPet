import Foundation

nonisolated extension LaundryDomain {
    struct CycleStateMachine: Sendable {
        nonisolated init() {}

        func start(
            id: UUID = UUID(),
            petID: UUID,
            routine: LaundryRoutine,
            now: Date
        ) throws -> CycleTransition {
            let validRoutine = try routine.validated()
            let cycle = try LaundryCycle(
                id: id,
                petID: petID,
                routineSnapshot: RoutineSnapshot(routine: validRoutine),
                status: .active,
                phase: .ready(stepIndex: 0),
                revision: 1,
                lastEventSequence: 2,
                startedAt: now,
                updatedAt: now
            )
            return CycleTransition(
                before: nil,
                after: cycle,
                events: [
                    event(.cycleStarted, cycle: cycle, sequence: 1, at: now),
                    event(.stepReady, cycle: cycle, sequence: 2, at: now, stepIndex: 0)
                ]
            )
        }

        /// Creates a cycle and begins its first step when that step is timed.
        ///
        /// The returned transition contains the complete event sequence so a
        /// persistence adapter can commit the aggregate, lease, and events in
        /// one transaction. A manual first step deliberately remains ready;
        /// starting a cycle must never count a manual task as completed.
        func startAndBeginTimedStep(
            id: UUID = UUID(),
            petID: UUID,
            routine: LaundryRoutine,
            now: Date
        ) throws -> CycleTransition {
            let started = try start(
                id: id,
                petID: petID,
                routine: routine,
                now: now
            )
            guard started.after.currentStep?.isTimed == true else {
                return started
            }

            let timing = try apply(.primaryAction, to: started.after, now: now)
            return CycleTransition(
                before: nil,
                after: timing.after,
                events: started.events + timing.events
            )
        }

        func apply(
            _ command: CycleCommand,
            to cycle: LaundryCycle,
            now: Date
        ) throws -> CycleTransition {
            try cycle.validate()
            // Device wall clocks can move backward. Deadlines still compare
            // against the actual wall time, while newly persisted aggregate
            // and event timestamps are clamped to preserve monotonic history.
            let effectiveNow = max(now, cycle.updatedAt)

            switch command {
            case .primaryAction:
                return try primaryAction(
                    cycle,
                    wallClockNow: now,
                    effectiveNow: effectiveNow
                )
            case .timerElapsed:
                return try timerElapsed(
                    cycle,
                    wallClockNow: now,
                    effectiveNow: effectiveNow
                )
            case let .addTime(duration):
                return try addTime(
                    duration,
                    cycle: cycle,
                    wallClockNow: now,
                    effectiveNow: effectiveNow
                )
            case let .cancel(reason):
                return try cancel(cycle, reason: reason, now: effectiveNow)
            }
        }

        private func primaryAction(
            _ cycle: LaundryCycle,
            wallClockNow: Date,
            effectiveNow: Date
        ) throws -> CycleTransition {
            guard cycle.status == .active, let phase = cycle.phase else {
                throw LaundryDomain.Error.invalidTransition
            }

            switch phase {
            case let .ready(stepIndex):
                let step = cycle.routineSnapshot.steps[stepIndex]
                switch step.behavior {
                case let .timed(duration):
                    let updated = try replacing(
                        cycle,
                        phase: .timing(
                            stepIndex: stepIndex,
                            startedAt: wallClockNow,
                            deadline: wallClockNow.addingTimeInterval(duration)
                        ),
                        updatedAt: effectiveNow
                    )
                    return CycleTransition(
                        before: cycle,
                        after: updated,
                        events: [event(
                            .stepStarted,
                            cycle: cycle,
                            at: effectiveNow,
                            stepIndex: stepIndex
                        )]
                    )
                case .manual:
                    return try completeStep(
                        cycle,
                        stepIndex: stepIndex,
                        now: effectiveNow
                    )
                }
            case .timing:
                throw LaundryDomain.Error.invalidTransition
            case let .awaitingAction(stepIndex, _):
                return try completeStep(
                    cycle,
                    stepIndex: stepIndex,
                    now: effectiveNow
                )
            }
        }

        private func timerElapsed(
            _ cycle: LaundryCycle,
            wallClockNow: Date,
            effectiveNow: Date
        ) throws -> CycleTransition {
            guard cycle.status == .active else {
                // Restoration may replay deadline reconciliation after a cycle
                // has already reached a terminal state.
                return unchanged(cycle)
            }
            guard case let .timing(stepIndex, _, deadline)? = cycle.phase else {
                // Replaying the same deadline while already awaiting action is
                // intentionally a no-op.
                return unchanged(cycle)
            }
            guard wallClockNow >= deadline else { return unchanged(cycle) }

            let updated = try replacing(
                cycle,
                phase: .awaitingAction(stepIndex: stepIndex, readyAt: deadline),
                updatedAt: effectiveNow
            )
            let eventTime = max(deadline, cycle.updatedAt)
            return CycleTransition(
                before: cycle,
                after: updated,
                events: [event(
                    .timerElapsed,
                    cycle: cycle,
                    at: eventTime,
                    stepIndex: stepIndex
                )]
            )
        }

        private func addTime(
            _ duration: TimeInterval,
            cycle: LaundryCycle,
            wallClockNow: Date,
            effectiveNow: Date
        ) throws -> CycleTransition {
            guard duration > 0, duration.isFinite else {
                throw LaundryDomain.Error.invalidDuration(duration)
            }
            guard cycle.status == .active, let phase = cycle.phase else {
                throw LaundryDomain.Error.invalidTransition
            }

            let updatedPhase: CyclePhase
            let stepIndex: Int
            switch phase {
            case let .timing(index, startedAt, deadline):
                stepIndex = index
                // Preserve the existing absolute deadline when the clock rolls
                // backward. Once actual wall time passes it, an extension is
                // measured from the user's current wall time.
                let base = max(wallClockNow, deadline)
                updatedPhase = .timing(
                    stepIndex: index,
                    startedAt: startedAt,
                    deadline: base.addingTimeInterval(duration)
                )
            case let .awaitingAction(index, _):
                guard cycle.routineSnapshot.steps[index].isTimed else {
                    throw LaundryDomain.Error.invalidTransition
                }
                stepIndex = index
                updatedPhase = .timing(
                    stepIndex: index,
                    startedAt: wallClockNow,
                    deadline: wallClockNow.addingTimeInterval(duration)
                )
            case .ready:
                throw LaundryDomain.Error.invalidTransition
            }

            let updated = try replacing(cycle, phase: updatedPhase, updatedAt: effectiveNow)
            return CycleTransition(
                before: cycle,
                after: updated,
                events: [
                    CycleEvent(
                        cycleID: cycle.id,
                        petID: cycle.petID,
                        kind: .timeAdded,
                        sequence: cycle.lastEventSequence + 1,
                        occurredAt: effectiveNow,
                        stepIndex: stepIndex,
                        addedTime: duration
                    )
                ]
            )
        }

        private func cancel(
            _ cycle: LaundryCycle,
            reason: String?,
            now: Date
        ) throws -> CycleTransition {
            if cycle.status == .cancelled { return unchanged(cycle) }
            guard cycle.status == .active else {
                throw LaundryDomain.Error.invalidTransition
            }

            let trimmedReason = reason?.trimmingCharacters(in: .whitespacesAndNewlines)
            let normalizedReason = trimmedReason?.isEmpty == true ? nil : trimmedReason
            let updated = try LaundryCycle(
                id: cycle.id,
                petID: cycle.petID,
                routineSnapshot: cycle.routineSnapshot,
                status: .cancelled,
                phase: nil,
                revision: cycle.revision + 1,
                lastEventSequence: cycle.lastEventSequence + 1,
                startedAt: cycle.startedAt,
                updatedAt: now,
                cancelledAt: now,
                cancellationReason: normalizedReason
            )
            return CycleTransition(
                before: cycle,
                after: updated,
                events: [
                    CycleEvent(
                        cycleID: cycle.id,
                        petID: cycle.petID,
                        kind: .cycleCancelled,
                        sequence: cycle.lastEventSequence + 1,
                        occurredAt: now,
                        stepIndex: cycle.phase?.stepIndex,
                        note: normalizedReason
                    )
                ]
            )
        }

        private func completeStep(
            _ cycle: LaundryCycle,
            stepIndex: Int,
            now: Date
        ) throws -> CycleTransition {
            let nextIndex = stepIndex + 1
            var events = [event(
                .stepCompleted,
                cycle: cycle,
                sequence: cycle.lastEventSequence + 1,
                at: now,
                stepIndex: stepIndex
            )]

            let updated: LaundryCycle
            if cycle.routineSnapshot.steps.indices.contains(nextIndex) {
                updated = try replacing(
                    cycle,
                    phase: .ready(stepIndex: nextIndex),
                    updatedAt: now,
                    eventCount: 2
                )
                events.append(event(
                    .stepReady,
                    cycle: cycle,
                    sequence: cycle.lastEventSequence + 2,
                    at: now,
                    stepIndex: nextIndex
                ))
            } else {
                updated = try LaundryCycle(
                    id: cycle.id,
                    petID: cycle.petID,
                    routineSnapshot: cycle.routineSnapshot,
                    status: .completed,
                    phase: nil,
                    revision: cycle.revision + 1,
                    lastEventSequence: cycle.lastEventSequence + 2,
                    startedAt: cycle.startedAt,
                    updatedAt: now,
                    completedAt: now
                )
                events.append(event(
                    .cycleCompleted,
                    cycle: cycle,
                    sequence: cycle.lastEventSequence + 2,
                    at: now
                ))
            }

            return CycleTransition(before: cycle, after: updated, events: events)
        }

        private func replacing(
            _ cycle: LaundryCycle,
            phase: CyclePhase,
            updatedAt: Date,
            eventCount: Int = 1
        ) throws -> LaundryCycle {
            try LaundryCycle(
                id: cycle.id,
                petID: cycle.petID,
                routineSnapshot: cycle.routineSnapshot,
                status: .active,
                phase: phase,
                revision: cycle.revision + 1,
                lastEventSequence: cycle.lastEventSequence + eventCount,
                startedAt: cycle.startedAt,
                updatedAt: updatedAt
            )
        }

        private func unchanged(_ cycle: LaundryCycle) -> CycleTransition {
            CycleTransition(before: cycle, after: cycle, events: [])
        }

        private func event(
            _ kind: CycleEventKind,
            cycle: LaundryCycle,
            sequence: Int? = nil,
            at date: Date,
            stepIndex: Int? = nil
        ) -> CycleEvent {
            CycleEvent(
                cycleID: cycle.id,
                petID: cycle.petID,
                kind: kind,
                sequence: sequence ?? cycle.lastEventSequence + 1,
                occurredAt: date,
                stepIndex: stepIndex
            )
        }
    }
}
