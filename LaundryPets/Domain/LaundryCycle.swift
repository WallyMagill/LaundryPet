import Foundation

nonisolated extension LaundryDomain {
    enum CycleStatus: String, Codable, CaseIterable, Sendable {
        case active
        case completed
        case cancelled
    }

    enum CyclePhase: Codable, Equatable, Sendable {
        case ready(stepIndex: Int)
        case timing(stepIndex: Int, startedAt: Date, deadline: Date)
        case awaitingAction(stepIndex: Int, readyAt: Date)

        var stepIndex: Int {
            switch self {
            case let .ready(stepIndex),
                 let .timing(stepIndex, _, _),
                 let .awaitingAction(stepIndex, _):
                return stepIndex
            }
        }

        var deadline: Date? {
            guard case let .timing(_, _, deadline) = self else { return nil }
            return deadline
        }

        var timerStartedAt: Date? {
            guard case let .timing(_, startedAt, _) = self else { return nil }
            return startedAt
        }
    }

    struct LaundryCycle: Codable, Equatable, Identifiable, Sendable {
        let id: UUID
        let petID: UUID
        /// A value copy taken when the cycle begins. Editing the source routine
        /// can never change an in-flight or historical cycle.
        let routineSnapshot: RoutineSnapshot
        let status: CycleStatus
        let phase: CyclePhase?
        /// Monotonic aggregate revision used to reject stale external actions.
        let revision: Int
        /// Sequence assigned to the most recently appended event.
        let lastEventSequence: Int
        let startedAt: Date
        let updatedAt: Date
        let completedAt: Date?
        let cancelledAt: Date?
        let cancellationReason: String?

        init(
            id: UUID = UUID(),
            petID: UUID,
            routineSnapshot: RoutineSnapshot,
            status: CycleStatus,
            phase: CyclePhase?,
            revision: Int,
            lastEventSequence: Int,
            startedAt: Date,
            updatedAt: Date,
            completedAt: Date? = nil,
            cancelledAt: Date? = nil,
            cancellationReason: String? = nil
        ) throws {
            self.id = id
            self.petID = petID
            self.routineSnapshot = routineSnapshot
            self.status = status
            self.phase = phase
            self.revision = revision
            self.lastEventSequence = lastEventSequence
            self.startedAt = startedAt
            self.updatedAt = updatedAt
            self.completedAt = completedAt
            self.cancelledAt = cancelledAt
            self.cancellationReason = cancellationReason
            try validate()
        }

        var currentStep: RoutineStep? {
            guard let phase,
                  routineSnapshot.steps.indices.contains(phase.stepIndex) else {
                return nil
            }
            return routineSnapshot.steps[phase.stepIndex]
        }

        var deadline: Date? { phase?.deadline }

        func validate() throws {
            try routineSnapshot.validate()
            guard revision > 0, lastEventSequence >= revision else {
                throw LaundryDomain.Error.invariantViolation("Cycle revision or event sequence is invalid")
            }
            guard updatedAt >= startedAt else {
                throw LaundryDomain.Error.nonMonotonicTime
            }

            if let phase {
                guard routineSnapshot.steps.indices.contains(phase.stepIndex) else {
                    throw LaundryDomain.Error.invalidStepIndex(phase.stepIndex)
                }
                if case let .timing(stepIndex, timerStartedAt, deadline) = phase {
                    // Phase timer dates are absolute wall-clock coordinates.
                    // They may predate the aggregate's chronological start
                    // after a device-clock rollback, while event timestamps
                    // and `updatedAt` remain monotonic.
                    guard timerStartedAt <= updatedAt else {
                        throw LaundryDomain.Error.nonMonotonicTime
                    }
                    guard deadline > timerStartedAt else {
                        throw LaundryDomain.Error.invariantViolation("A timer deadline must follow its start")
                    }
                    let step = routineSnapshot.steps[stepIndex]
                    guard step.isTimed else {
                        throw LaundryDomain.Error.invariantViolation("A manual step cannot own a timer")
                    }
                }
                if case let .awaitingAction(_, readyAt) = phase,
                   readyAt > updatedAt {
                    throw LaundryDomain.Error.nonMonotonicTime
                }
            }

            switch status {
            case .active:
                guard phase != nil,
                      completedAt == nil,
                      cancelledAt == nil,
                      cancellationReason == nil else {
                    throw LaundryDomain.Error.invariantViolation("Active cycle contains terminal state")
                }
            case .completed:
                guard phase == nil,
                      let completedAt,
                      completedAt >= startedAt,
                      completedAt == updatedAt,
                      cancelledAt == nil,
                      cancellationReason == nil else {
                    throw LaundryDomain.Error.invariantViolation("Completed cycle is malformed")
                }
            case .cancelled:
                guard phase == nil,
                      completedAt == nil,
                      let cancelledAt,
                      cancelledAt >= startedAt,
                      cancelledAt == updatedAt else {
                    throw LaundryDomain.Error.invariantViolation("Cancelled cycle is malformed")
                }
            }
        }
    }

    enum CycleEventKind: String, Codable, CaseIterable, Sendable {
        case cycleStarted
        case stepReady
        case stepStarted
        case timerElapsed
        case stepCompleted
        case timeAdded
        case cycleCompleted
        case cycleCancelled
    }

    struct CycleEvent: Codable, Equatable, Identifiable, Sendable {
        let id: UUID
        let cycleID: UUID
        let petID: UUID
        let kind: CycleEventKind
        let sequence: Int
        let occurredAt: Date
        let stepIndex: Int?
        let addedTime: TimeInterval?
        let note: String?

        init(
            id: UUID = UUID(),
            cycleID: UUID,
            petID: UUID,
            kind: CycleEventKind,
            sequence: Int,
            occurredAt: Date,
            stepIndex: Int? = nil,
            addedTime: TimeInterval? = nil,
            note: String? = nil
        ) {
            self.id = id
            self.cycleID = cycleID
            self.petID = petID
            self.kind = kind
            self.sequence = sequence
            self.occurredAt = occurredAt
            self.stepIndex = stepIndex
            self.addedTime = addedTime
            self.note = note
        }
    }

    enum CycleCommand: Equatable, Sendable {
        /// Starts a timed step, completes a manual step, or confirms an elapsed
        /// timed step. Timers never invoke this action automatically.
        case primaryAction
        /// Reconciles an absolute deadline. Calling it more than once is safe.
        case timerElapsed
        case addTime(TimeInterval)
        case cancel(reason: String?)
    }

    struct CycleTransition: Equatable, Sendable {
        let before: LaundryCycle?
        let after: LaundryCycle
        let events: [CycleEvent]

        var didChange: Bool { before != after }
    }
}
