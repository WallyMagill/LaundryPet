import Foundation

nonisolated struct LaundryPetSnapshot: Equatable, Sendable {
    let pet: LaundryDomain.Pet
    let routine: LaundryDomain.LaundryRoutine
    let activeCycle: LaundryDomain.LaundryCycle?
    let cycles: [LaundryDomain.LaundryCycle]
    let events: [LaundryDomain.CycleEvent]
    let history: LaundryDomain.HistorySummary
    let careState: LaundryDomain.CareState
    let nextDueDate: Date?
}

nonisolated enum NotificationSyncHealth: String, Equatable, Sendable {
    case synchronized
    case inactive
    case degraded
}

nonisolated struct NotificationSyncStatus: Equatable, Sendable {
    let health: NotificationSyncHealth
    let warning: String?

    static let synchronized = NotificationSyncStatus(
        health: .synchronized,
        warning: nil
    )
}

nonisolated struct LaundryApplicationSnapshot: Equatable, Sendable {
    /// Strictly increases for every snapshot produced by this engine instance.
    /// UI consumers can use it to reject a result older than one already applied.
    let generation: UInt64
    let generatedAt: Date
    let pets: [LaundryPetSnapshot]
    let notificationAuthorization: NotificationAuthorizationSnapshot
    let notificationSync: NotificationSyncStatus
}

nonisolated enum LaundryEngineMutation: String, Equatable, Sendable {
    case reconcileCycles
    case createPet
    case updatePet
    case deletePet
    case deleteAllData
    case startCycle
    case primaryAction
    case addTime
    case cancelCycle
    case notificationAction
}

nonisolated enum LaundryEngineError: Error, Equatable, Sendable {
    /// The requested mutation returned successfully from the durable store, but
    /// the engine could not construct the refreshed view of that committed data.
    case committedButSnapshotUnavailable(
        operation: LaundryEngineMutation,
        underlyingDescription: String
    )
}

extension LaundryEngineError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .committedButSnapshotUnavailable:
            String(localized: "Your change was saved, but Laundry Pets couldn’t refresh its view of the data. Refresh to continue.")
        }
    }
}

actor LaundryEngine {
    private let store: any LaundryStore
    private let clock: ClockClient
    private let calendar: CalendarClient
    private let reminderCalendar: Calendar
    private let notificationClient: any NotificationClient
    private let notificationReconciler: NotificationReconciler
    private let operationGate = LaundryEngineOperationGate()
    private var snapshotGeneration: UInt64 = 0

    init(
        store: any LaundryStore,
        clock: ClockClient = .live,
        calendar: CalendarClient = .live,
        reminderCalendar: Calendar = .autoupdatingCurrent,
        notificationClient: any NotificationClient
    ) {
        self.store = store
        self.clock = clock
        self.calendar = calendar
        self.reminderCalendar = reminderCalendar
        self.notificationClient = notificationClient
        notificationReconciler = NotificationReconciler(client: notificationClient)
    }

    func bootstrap(preferences: AppPreferences) async throws -> LaundryApplicationSnapshot {
        try await serialized {
            await notificationClient.registerCategories()
            return try await refreshLocked(preferences: preferences)
        }
    }

    func currentDate() -> Date {
        clock.now()
    }

    func refresh(preferences: AppPreferences) async throws -> LaundryApplicationSnapshot {
        try await serialized {
            try await refreshLocked(preferences: preferences)
        }
    }

    func createPet(
        _ pet: LaundryDomain.Pet,
        routine: LaundryDomain.LaundryRoutine,
        preferences: AppPreferences
    ) async throws -> LaundryApplicationSnapshot {
        try await serialized {
            try await store.createPet(pet, routine: routine)
            return try await postCommitSnapshot(
                operation: .createPet,
                preferences: preferences
            )
        }
    }

    func updatePet(
        _ pet: LaundryDomain.Pet,
        routine: LaundryDomain.LaundryRoutine,
        preferences: AppPreferences
    ) async throws -> LaundryApplicationSnapshot {
        try await serialized {
            try await store.updatePet(pet, routine: routine, at: clock.now())
            return try await postCommitSnapshot(
                operation: .updatePet,
                preferences: preferences
            )
        }
    }

    func deletePet(
        id: UUID,
        preferences: AppPreferences
    ) async throws -> LaundryApplicationSnapshot {
        try await serialized {
            try await store.deletePet(id: id)
            await removeDeliveredNotifications(forDeletedPetID: id)
            return try await postCommitSnapshot(
                operation: .deletePet,
                preferences: preferences
            )
        }
    }

    func deleteAllData(preferences: AppPreferences) async throws -> LaundryApplicationSnapshot {
        try await serialized {
            try await store.deleteAllData()
            await removeAllAppOwnedDeliveredNotifications()
            return try await postCommitSnapshot(
                operation: .deleteAllData,
                preferences: preferences
            )
        }
    }

    func startCycle(
        petID: UUID,
        preferences: AppPreferences
    ) async throws -> LaundryApplicationSnapshot {
        try await serialized {
            guard let pet = try await store.fetchPet(id: petID) else {
                throw LaundryDomain.Error.petNotFound(petID)
            }
            _ = try await store.startCycle(
                petID: petID,
                routineID: pet.defaultRoutineID,
                at: clock.now()
            )
            return try await postCommitSnapshot(
                operation: .startCycle,
                preferences: preferences
            )
        }
    }

    func primaryAction(
        cycleID: UUID,
        expectedRevision: Int,
        preferences: AppPreferences
    ) async throws -> LaundryApplicationSnapshot {
        try await serialized {
            _ = try await store.apply(
                .primaryAction,
                to: cycleID,
                expectedRevision: expectedRevision,
                at: clock.now()
            )
            return try await postCommitSnapshot(
                operation: .primaryAction,
                preferences: preferences
            )
        }
    }

    func addTime(
        to cycleID: UUID,
        expectedRevision: Int,
        duration: TimeInterval,
        preferences: AppPreferences
    ) async throws -> LaundryApplicationSnapshot {
        try await serialized {
            _ = try await store.apply(
                .addTime(duration),
                to: cycleID,
                expectedRevision: expectedRevision,
                at: clock.now()
            )
            return try await postCommitSnapshot(
                operation: .addTime,
                preferences: preferences
            )
        }
    }

    func cancelCycle(
        id: UUID,
        expectedRevision: Int,
        preferences: AppPreferences
    ) async throws -> LaundryApplicationSnapshot {
        try await serialized {
            _ = try await store.apply(
                .cancel(reason: "Ended by user"),
                to: id,
                expectedRevision: expectedRevision,
                at: clock.now()
            )
            return try await postCommitSnapshot(
                operation: .cancelCycle,
                preferences: preferences
            )
        }
    }

    func requestNotificationAuthorization() async throws -> NotificationAuthorizationSnapshot {
        try await serialized {
            try await notificationClient.requestAuthorization()
        }
    }

    func notificationAuthorization() async throws -> NotificationAuthorizationSnapshot {
        try await serialized {
            await notificationClient.authorizationSnapshot()
        }
    }

    func handleNotificationAction(
        payload: NotificationPayload,
        action: NotificationResponseAction,
        preferences: AppPreferences
    ) async throws -> LaundryApplicationSnapshot {
        try await serialized {
            let now = clock.now()
            let reconciled = try await store.reconcileActiveCycles(at: now)
            let didApplyAction = try await applyNotificationActionIfCurrent(
                payload: payload,
                action: action,
                at: now
            )
            if didApplyAction || !reconciled.isEmpty {
                return try await postCommitSnapshot(
                    operation: didApplyAction ? .notificationAction : .reconcileCycles,
                    at: now,
                    reconcileCycles: false,
                    preferences: preferences
                )
            }
            return try await makeSnapshot(at: now, preferences: preferences)
        }
    }

    private func refreshLocked(
        preferences: AppPreferences
    ) async throws -> LaundryApplicationSnapshot {
        let now = clock.now()
        let reconciled = try await store.reconcileActiveCycles(at: now)
        if reconciled.isEmpty {
            return try await makeSnapshot(at: now, preferences: preferences)
        }
        return try await postCommitSnapshot(
            operation: .reconcileCycles,
            at: now,
            reconcileCycles: false,
            preferences: preferences
        )
    }

    private func postCommitSnapshot(
        operation: LaundryEngineMutation,
        at now: Date? = nil,
        reconcileCycles: Bool = true,
        preferences: AppPreferences
    ) async throws -> LaundryApplicationSnapshot {
        do {
            let snapshotDate = now ?? clock.now()
            if reconcileCycles {
                _ = try await store.reconcileActiveCycles(at: snapshotDate)
            }
            return try await makeSnapshot(at: snapshotDate, preferences: preferences)
        } catch let error as LaundryEngineError {
            throw error
        } catch {
            throw LaundryEngineError.committedButSnapshotUnavailable(
                operation: operation,
                underlyingDescription: String(reflecting: error)
            )
        }
    }

    private func applyNotificationActionIfCurrent(
        payload: NotificationPayload,
        action: NotificationResponseAction,
        at now: Date
    ) async throws -> Bool {
        switch action {
        case .defaultOpen, .openPet:
            return false
        case .completeStep:
            guard payload.kind == .nextAction,
                  let cycleID = payload.cycleID,
                  let expectedRevision = payload.revision,
                  let stepIndex = payload.stepIndex,
                  let cycle = try await store.fetchCycle(id: cycleID),
                  cycle.petID == payload.petID,
                  cycle.revision == expectedRevision,
                  cycle.phase?.stepIndex == stepIndex,
                  case .awaitingAction? = cycle.phase else {
                return false
            }
            _ = try await store.apply(
                .primaryAction,
                to: cycleID,
                expectedRevision: expectedRevision,
                at: now
            )
            return true
        case .startCycle:
            guard payload.kind == .dueReminder,
                  let suppliedToken = payload.dueStateToken,
                  let pet = try await store.fetchPet(id: payload.petID),
                  pet.activeCycleID == nil,
                  let routine = try await store.fetchRoutine(id: pet.defaultRoutineID),
                  let nextDueDate = try pet.nextDueDate(
                      routine: routine,
                      calendar: calendar
                  ),
                  now >= nextDueDate,
                  suppliedToken == (try dueStateToken(
                      pet: pet,
                      routine: routine,
                      nextDueDate: nextDueDate
                  )) else {
                return false
            }
            _ = try await store.startCycle(
                petID: pet.id,
                routineID: pet.defaultRoutineID,
                at: now
            )
            return true
        }
    }

    private func makeSnapshot(
        at now: Date,
        preferences: AppPreferences
    ) async throws -> LaundryApplicationSnapshot {
        let pets = try await store.fetchPets()
        var petSnapshots: [LaundryPetSnapshot] = []
        petSnapshots.reserveCapacity(pets.count)

        for pet in pets {
            guard let routine = try await store.fetchRoutine(id: pet.defaultRoutineID) else {
                throw LaundryDomain.Error.routineNotFound(pet.defaultRoutineID)
            }
            let activeCycle = try await store.fetchActiveCycle(petID: pet.id)
            let cycles = try await store.fetchCycles(petID: pet.id)
            var events: [LaundryDomain.CycleEvent] = []
            for cycle in cycles {
                events.append(contentsOf: try await store.fetchEvents(cycleID: cycle.id))
            }
            let history = try await store.historySummary(petID: pet.id)
            let careState = try pet.careState(
                routine: routine,
                activeCycle: activeCycle,
                now: now,
                calendar: calendar
            )
            let nextDueDate = try pet.nextDueDate(routine: routine, calendar: calendar)
            petSnapshots.append(
                LaundryPetSnapshot(
                    pet: pet,
                    routine: routine,
                    activeCycle: activeCycle,
                    cycles: cycles,
                    events: events,
                    history: history,
                    careState: careState,
                    nextDueDate: nextDueDate
                )
            )
        }

        let planningSnapshot = try notificationPlanningSnapshot(
            pets: petSnapshots,
            now: now,
            preferences: preferences
        )
        let plan = NotificationPlanner.plan(from: planningSnapshot)
        let authorization: NotificationAuthorizationSnapshot
        let notificationSync: NotificationSyncStatus
        do {
            let result = try await notificationReconciler.reconcile(
                plan: plan,
                appNotificationsEnabled: preferences.notificationsEnabled
            )
            authorization = result.authorization
            notificationSync = notificationSyncStatus(from: result)
        } catch {
            authorization = await notificationClient.authorizationSnapshot()
            notificationSync = NotificationSyncStatus(
                health: .degraded,
                warning: String(localized: "Reminders couldn’t be updated. Laundry Pets will try again automatically.")
            )
        }

        snapshotGeneration += 1
        return LaundryApplicationSnapshot(
            generation: snapshotGeneration,
            generatedAt: now,
            pets: petSnapshots,
            notificationAuthorization: authorization,
            notificationSync: notificationSync
        )
    }

    private func notificationPlanningSnapshot(
        pets: [LaundryPetSnapshot],
        now: Date,
        preferences: AppPreferences
    ) throws -> NotificationPlanningSnapshot {
        let nextActions = pets.compactMap { snapshot -> NextActionNotificationInput? in
            guard let cycle = snapshot.activeCycle,
                  case let .timing(stepIndex, _, deadline)? = cycle.phase else {
                return nil
            }
            return NextActionNotificationInput(
                petID: snapshot.pet.id,
                cycleID: cycle.id,
                stepIndex: stepIndex,
                revision: cycle.revision + 1,
                petName: snapshot.pet.name,
                actionName: nextActionName(cycle: cycle, stepIndex: stepIndex),
                fireDate: deadline
            )
        }
        let dueReminders = try pets.compactMap { snapshot -> DueReminderNotificationInput? in
            guard snapshot.activeCycle == nil,
                  let nextDueDate = snapshot.nextDueDate,
                  let fireDate = Self.userSafeReminderFireDate(
                      dueDate: nextDueDate,
                      referenceDate: now,
                      calendar: reminderCalendar
                  ) else {
                return nil
            }
            return DueReminderNotificationInput(
                petID: snapshot.pet.id,
                revision: nil,
                dueStateToken: try dueStateToken(
                    pet: snapshot.pet,
                    routine: snapshot.routine,
                    nextDueDate: nextDueDate
                ),
                petName: snapshot.pet.name,
                fireDate: fireDate
            )
        }
        return NotificationPlanningSnapshot(
            referenceDate: now,
            notificationSoundsEnabled: preferences.notificationSoundsEnabled,
            stageCompletionRemindersEnabled: preferences.stageCompletionRemindersEnabled,
            careDueRemindersEnabled: preferences.careDueRemindersEnabled,
            nextActions: nextActions,
            dueReminders: dueReminders
        )
    }

    nonisolated static func userSafeReminderFireDate(
        dueDate: Date,
        referenceDate: Date,
        calendar: Calendar
    ) -> Date? {
        guard dueDate > referenceDate else { return nil }
        let sameDayTenAM = calendar.date(
            bySettingHour: 10,
            minute: 0,
            second: 0,
            of: dueDate
        )
        let candidate: Date?
        if let sameDayTenAM, sameDayTenAM >= dueDate {
            candidate = sameDayTenAM
        } else {
            candidate = calendar.nextDate(
                after: dueDate,
                matching: DateComponents(hour: 10, minute: 0, second: 0),
                matchingPolicy: .nextTime,
                repeatedTimePolicy: .first,
                direction: .forward
            )
        }
        guard let candidate else { return nil }
        return candidate > referenceDate ? candidate : nil
    }

    private func notificationSyncStatus(
        from result: NotificationReconciliationResult
    ) -> NotificationSyncStatus {
        switch result.disposition {
        case .applied where !result.deferredIdentifiers.isEmpty:
            NotificationSyncStatus(
                health: .degraded,
                warning: String(localized: "Some reminders are waiting for notification capacity. Laundry Pets will try again automatically.")
            )
        case .applied:
            .synchronized
        case .disabledByPreference,
             .authorizationDenied,
             .authorizationNotDetermined,
             .authorizationUnavailable:
            NotificationSyncStatus(health: .inactive, warning: nil)
        }
    }

    private func dueStateToken(
        pet: LaundryDomain.Pet,
        routine: LaundryDomain.LaundryRoutine,
        nextDueDate: Date
    ) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let routineStateToken = (try encoder.encode(routine)).base64EncodedString()
        return DueReminderStateToken.make(
            facts: DueReminderStateFacts(
                petID: pet.id,
                routineStateToken: routineStateToken,
                careAnchorDate: pet.careAnchorDate,
                lastCompletedAt: pet.lastCompletedAt,
                completedCycleCount: pet.completedCycleCount,
                nextDueDate: nextDueDate
            )
        )
    }

    private func nextActionName(cycle: LaundryDomain.LaundryCycle, stepIndex: Int) -> String {
        let nextIndex = stepIndex + 1
        if cycle.routineSnapshot.steps.indices.contains(nextIndex) {
            return String(localized: "move to \(cycle.routineSnapshot.steps[nextIndex].displayName.lowercased())")
        }
        return String(localized: "finish \(cycle.routineSnapshot.steps[stepIndex].displayName.lowercased())")
    }

    private func serialized<T: Sendable>(
        _ operation: () async throws -> T
    ) async throws -> T {
        let token = UUID()
        try await operationGate.acquire(token: token)
        do {
            try Task.checkCancellation()
            let value = try await operation()
            await operationGate.release(token: token)
            return value
        } catch {
            await operationGate.release(token: token)
            throw error
        }
    }
}

private extension LaundryEngine {
    func removeDeliveredNotifications(forDeletedPetID petID: UUID) async {
        let identifiers = await notificationClient.deliveredRequests()
            .filter {
                LaundryNotificationIdentifier.isAppOwned($0.identifier)
                    && $0.payload?.petID == petID
            }
            .map(\.identifier)
        await notificationClient.removeDeliveredRequests(withIdentifiers: identifiers)
    }

    func removeAllAppOwnedDeliveredNotifications() async {
        let identifiers = await notificationClient.deliveredRequests()
            .map(\.identifier)
            .filter(LaundryNotificationIdentifier.isAppOwned)
        await notificationClient.removeDeliveredRequests(withIdentifiers: identifiers)
    }
}

private actor LaundryEngineOperationGate {
    private struct Waiter {
        let token: UUID
        let continuation: CheckedContinuation<Void, Error>
    }

    private var owner: UUID?
    private var waiters: [Waiter] = []

    func acquire(token: UUID) async throws {
        try Task.checkCancellation()
        if owner == nil {
            owner = token
            return
        }

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                waiters.append(Waiter(token: token, continuation: continuation))
            }
        } onCancel: {
            Task { await self.cancelWaiting(token: token) }
        }
    }

    func release(token: UUID) {
        guard owner == token else { return }
        grantNextWaiter()
    }

    private func cancelWaiting(token: UUID) {
        guard owner != token,
              let index = waiters.firstIndex(where: { $0.token == token }) else {
            return
        }
        let waiter = waiters.remove(at: index)
        waiter.continuation.resume(throwing: CancellationError())
    }

    private func grantNextWaiter() {
        guard !waiters.isEmpty else {
            owner = nil
            return
        }
        let waiter = waiters.removeFirst()
        owner = waiter.token
        waiter.continuation.resume()
    }
}
