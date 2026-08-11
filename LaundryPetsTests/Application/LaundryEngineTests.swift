import Foundation
import SwiftData
import Testing
@testable import LaundryPets

@MainActor
@Suite("Laundry engine consistency")
struct LaundryEngineTests {
    private let startDate = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("A reminder failure cannot turn a committed pet creation into a reported failure")
    func notificationFailureReturnsCommittedSnapshotAndRetries() async throws {
        let store = try makeStore()
        let notifications = RecordingNotificationClient(
            authorization: .authorized,
            scheduleFailureAtAttempt: 0
        )
        let engine = LaundryEngine(
            store: store,
            clock: .constant(startDate),
            calendar: .gregorianUTC,
            reminderCalendar: utcCalendar,
            notificationClient: notifications
        )
        let fixture = try makeTimedFixture(name: "Towels")

        let committed = try await engine.createPet(
            fixture.pet,
            routine: fixture.routine,
            preferences: .defaults
        )

        #expect(committed.pets.map(\.pet.id) == [fixture.pet.id])
        #expect(committed.notificationSync.health == .degraded)
        #expect(committed.notificationSync.warning != nil)
        #expect(try await store.fetchPet(id: fixture.pet.id) != nil)

        let retried = try await engine.refresh(preferences: .defaults)
        #expect(retried.generation > committed.generation)
        #expect(retried.notificationSync == .synchronized)
        #expect(await notifications.recordedState().scheduleAttemptCount == 2)
    }

    @Test("A failed post-commit read reports that the mutation was saved")
    func postCommitReadFailureIsTruthful() async throws {
        let durableStore = try makeStore()
        let faultingStore = SnapshotReadFaultLaundryStore(base: durableStore)
        let engine = LaundryEngine(
            store: faultingStore,
            clock: .constant(startDate),
            calendar: .gregorianUTC,
            reminderCalendar: utcCalendar,
            notificationClient: RecordingNotificationClient(authorization: .notDetermined)
        )
        let fixture = try makeTimedFixture(name: "Saved towels")

        do {
            _ = try await engine.createPet(
                fixture.pet,
                routine: fixture.routine,
                preferences: .defaults
            )
            Issue.record("Expected the injected snapshot read fault")
        } catch let error as LaundryEngineError {
            guard case let .committedButSnapshotUnavailable(operation, description) = error else {
                Issue.record("Unexpected engine error: \(error)")
                return
            }
            #expect(operation == .createPet)
            #expect(description.contains("snapshotReadFailed"))
        }

        #expect(try await durableStore.fetchPet(id: fixture.pet.id) != nil)
    }

    @Test("Start is atomic: timed first steps begin and manual one-step routines stay ready")
    func atomicStartSemantics() async throws {
        let notifications = RecordingNotificationClient(authorization: .notDetermined)
        let store = try makeStore()
        let engine = LaundryEngine(
            store: store,
            clock: .constant(startDate),
            calendar: .gregorianUTC,
            reminderCalendar: utcCalendar,
            notificationClient: notifications
        )
        let timed = try makeTimedFixture(name: "Sheets")
        _ = try await engine.createPet(
            timed.pet,
            routine: timed.routine,
            preferences: .defaults
        )

        let timedSnapshot = try await engine.startCycle(
            petID: timed.pet.id,
            preferences: .defaults
        )
        let timedCycle = try #require(timedSnapshot.pets.first?.activeCycle)
        guard case let .timing(stepIndex, startedAt, deadline)? = timedCycle.phase else {
            Issue.record("A timed first step must begin in the atomic start transaction")
            return
        }
        #expect(stepIndex == 0)
        #expect(startedAt == startDate)
        #expect(deadline == startDate.addingTimeInterval(60))
        #expect(timedCycle.revision == 2)

        let manualStore = try makeStore()
        let manualEngine = LaundryEngine(
            store: manualStore,
            clock: .constant(startDate),
            calendar: .gregorianUTC,
            reminderCalendar: utcCalendar,
            notificationClient: RecordingNotificationClient(authorization: .notDetermined)
        )
        let manual = try makeManualFixture(name: "Delicates")
        _ = try await manualEngine.createPet(
            manual.pet,
            routine: manual.routine,
            preferences: .defaults
        )

        let manualSnapshot = try await manualEngine.startCycle(
            petID: manual.pet.id,
            preferences: .defaults
        )
        let manualCycle = try #require(manualSnapshot.pets.first?.activeCycle)
        #expect(manualCycle.phase == .ready(stepIndex: 0))
        #expect(manualCycle.status == .active)
        #expect(manualCycle.revision == 1)
        #expect(manualSnapshot.pets.first?.history.totalCompleted == 0)
    }

    @Test("Whole engine operations are ordered and a cancelled waiter cannot strand the lane")
    func serializedOperationsAndCancellationSafeHandoff() async throws {
        let store = try makeStore()
        let fixture = try makeTimedFixture(name: "Clothes")
        try await store.createPet(fixture.pet, routine: fixture.routine)
        let notifications = BlockingFirstScheduleNotificationClient()
        let engine = LaundryEngine(
            store: store,
            clock: .constant(startDate),
            calendar: .gregorianUTC,
            reminderCalendar: utcCalendar,
            notificationClient: notifications
        )

        let first = Task { try await engine.refresh(preferences: .defaults) }
        await notifications.waitForFirstSchedule()

        let cancelled = Task { try await engine.refresh(preferences: .defaults) }
        let third = Task { try await engine.refresh(preferences: .defaults) }
        cancelled.cancel()
        for _ in 0..<50 {
            await Task.yield()
        }

        #expect(await notifications.scheduleAttemptCount() == 1)
        await notifications.releaseFirstSchedule()

        let firstSnapshot = try await first.value
        await #expect(throws: CancellationError.self) {
            _ = try await cancelled.value
        }
        let thirdSnapshot = try await third.value
        #expect(thirdSnapshot.generation > firstSnapshot.generation)
    }

    @Test("A due action is ignored after an edit even when the due date is unchanged")
    func staleDueActionAfterRoutineEdit() async throws {
        let clock = LockedTestClock(startDate)
        let notifications = RecordingNotificationClient(authorization: .authorized)
        let store = try makeStore()
        let engine = LaundryEngine(
            store: store,
            clock: ClockClient(now: clock.now),
            calendar: .gregorianUTC,
            reminderCalendar: utcCalendar,
            notificationClient: notifications
        )
        let fixture = try makeManualFixture(name: "Towels")
        _ = try await engine.createPet(
            fixture.pet,
            routine: fixture.routine,
            preferences: .defaults
        )
        let oldPayload = try #require(
            await notifications.recordedState().scheduled.last?.payload
        )

        var editedRoutine = fixture.routine
        editedRoutine.name = "Same cadence, changed routine"
        var editedPet = try #require(try await store.fetchPet(id: fixture.pet.id))
        editedPet.name = "Towels"
        _ = try await engine.updatePet(
            editedPet,
            routine: editedRoutine,
            preferences: .defaults
        )

        clock.set(startDate.addingTimeInterval(2 * 24 * 60 * 60))
        let afterStaleAction = try await engine.handleNotificationAction(
            payload: oldPayload,
            action: .startCycle,
            preferences: .defaults
        )
        #expect(afterStaleAction.pets.first?.activeCycle == nil)
        #expect(try await store.fetchCycles(petID: fixture.pet.id).isEmpty)
    }

    @Test("A current due action starts exactly one cycle")
    func currentDueActionStartsCycle() async throws {
        let clock = LockedTestClock(startDate)
        let notifications = RecordingNotificationClient(authorization: .authorized)
        let store = try makeStore()
        let engine = LaundryEngine(
            store: store,
            clock: ClockClient(now: clock.now),
            calendar: .gregorianUTC,
            reminderCalendar: utcCalendar,
            notificationClient: notifications
        )
        let fixture = try makeManualFixture(name: "Current towels")
        _ = try await engine.createPet(
            fixture.pet,
            routine: fixture.routine,
            preferences: .defaults
        )
        let payload = try #require(
            await notifications.recordedState().scheduled.last?.payload
        )
        clock.set(startDate.addingTimeInterval(2 * 24 * 60 * 60))

        let started = try await engine.handleNotificationAction(
            payload: payload,
            action: .startCycle,
            preferences: .defaults
        )
        let active = try #require(started.pets.first?.activeCycle)
        #expect(active.phase == .ready(stepIndex: 0))
        #expect(try await store.fetchCycles(petID: fixture.pet.id).count == 1)

        let duplicate = try await engine.handleNotificationAction(
            payload: payload,
            action: .startCycle,
            preferences: .defaults
        )
        #expect(duplicate.pets.first?.activeCycle?.id == active.id)
        #expect(try await store.fetchCycles(petID: fixture.pet.id).count == 1)
    }

    @Test("A due action is ignored after the represented care state was completed")
    func staleDueActionAfterCompletion() async throws {
        let clock = LockedTestClock(startDate)
        let notifications = RecordingNotificationClient(authorization: .authorized)
        let store = try makeStore()
        let engine = LaundryEngine(
            store: store,
            clock: ClockClient(now: clock.now),
            calendar: .gregorianUTC,
            reminderCalendar: utcCalendar,
            notificationClient: notifications
        )
        let fixture = try makeManualFixture(name: "Gym clothes")
        _ = try await engine.createPet(
            fixture.pet,
            routine: fixture.routine,
            preferences: .defaults
        )
        let oldPayload = try #require(
            await notifications.recordedState().scheduled.last?.payload
        )

        clock.set(startDate.addingTimeInterval(2 * 24 * 60 * 60))
        let started = try await engine.startCycle(
            petID: fixture.pet.id,
            preferences: .defaults
        )
        let cycle = try #require(started.pets.first?.activeCycle)
        let completed = try await engine.primaryAction(
            cycleID: cycle.id,
            expectedRevision: cycle.revision,
            preferences: .defaults
        )
        #expect(completed.pets.first?.history.totalCompleted == 1)

        let afterStaleAction = try await engine.handleNotificationAction(
            payload: oldPayload,
            action: .startCycle,
            preferences: .defaults
        )
        #expect(afterStaleAction.pets.first?.activeCycle == nil)
        #expect(afterStaleAction.pets.first?.history.totalCompleted == 1)
        #expect(try await store.fetchCycles(petID: fixture.pet.id).count == 1)
    }

    @Test("A mutating notification action must agree with the payload kind")
    func notificationActionKindCoherence() async throws {
        let clock = LockedTestClock(startDate)
        let notifications = RecordingNotificationClient(authorization: .authorized)
        let store = try makeStore()
        let engine = LaundryEngine(
            store: store,
            clock: ClockClient(now: clock.now),
            calendar: .gregorianUTC,
            reminderCalendar: utcCalendar,
            notificationClient: notifications
        )
        let fixture = try makeManualFixture(name: "Sheets")
        _ = try await engine.createPet(
            fixture.pet,
            routine: fixture.routine,
            preferences: .defaults
        )
        let duePayload = try #require(
            await notifications.recordedState().scheduled.last?.payload
        )
        clock.set(startDate.addingTimeInterval(2 * 24 * 60 * 60))

        let snapshot = try await engine.handleNotificationAction(
            payload: duePayload,
            action: .completeStep,
            preferences: .defaults
        )
        #expect(snapshot.pets.first?.activeCycle == nil)
    }

    @Test("Deleting a pet removes only its decoded app-owned delivered notifications")
    func deletePetSelectivelyRemovesDeliveredNotifications() async throws {
        let store = try makeStore()
        let deletedFixture = try makeManualFixture(name: "Deleted pet")
        let retainedFixture = try makeManualFixture(name: "Retained pet")
        try await store.createPet(deletedFixture.pet, routine: deletedFixture.routine)
        try await store.createPet(retainedFixture.pet, routine: retainedFixture.routine)

        let matchingIdentifier = "lp.test.deleted"
        let otherPetIdentifier = "lp.test.retained"
        let malformedAppIdentifier = "lp.test.malformed"
        let foreignIdentifier = "other-app.notification"
        let notifications = RecordingNotificationClient(
            authorization: .notDetermined,
            delivered: [
                DeliveredNotificationRequest(
                    identifier: matchingIdentifier,
                    payload: duePayload(petID: deletedFixture.pet.id)
                ),
                DeliveredNotificationRequest(
                    identifier: otherPetIdentifier,
                    payload: duePayload(petID: retainedFixture.pet.id)
                ),
                DeliveredNotificationRequest(
                    identifier: malformedAppIdentifier,
                    payload: nil
                ),
                DeliveredNotificationRequest(
                    identifier: foreignIdentifier,
                    payload: duePayload(petID: deletedFixture.pet.id)
                )
            ]
        )
        let engine = LaundryEngine(
            store: store,
            clock: .constant(startDate),
            calendar: .gregorianUTC,
            reminderCalendar: utcCalendar,
            notificationClient: notifications
        )

        let snapshot = try await engine.deletePet(
            id: deletedFixture.pet.id,
            preferences: .defaults
        )

        #expect(snapshot.pets.map(\.pet.id) == [retainedFixture.pet.id])
        let notificationState = await notifications.recordedState()
        #expect(notificationState.removedDelivered == [[matchingIdentifier]])
        #expect(Set(notificationState.delivered.map(\.identifier)) == [
            otherPetIdentifier,
            malformedAppIdentifier,
            foreignIdentifier
        ])
    }

    @Test("Deleting all data removes every app-owned delivered notification")
    func deleteAllDataRemovesAppOwnedDeliveredNotifications() async throws {
        let store = try makeStore()
        let fixture = try makeManualFixture(name: "Deleted pet")
        try await store.createPet(fixture.pet, routine: fixture.routine)

        let decodedAppIdentifier = "lp.test.decoded"
        let malformedAppIdentifier = "lp.test.malformed"
        let foreignIdentifier = "other-app.notification"
        let notifications = RecordingNotificationClient(
            authorization: .notDetermined,
            delivered: [
                DeliveredNotificationRequest(
                    identifier: decodedAppIdentifier,
                    payload: duePayload(petID: fixture.pet.id)
                ),
                DeliveredNotificationRequest(
                    identifier: malformedAppIdentifier,
                    payload: nil
                ),
                DeliveredNotificationRequest(
                    identifier: foreignIdentifier,
                    payload: duePayload(petID: fixture.pet.id)
                )
            ]
        )
        let engine = LaundryEngine(
            store: store,
            clock: .constant(startDate),
            calendar: .gregorianUTC,
            reminderCalendar: utcCalendar,
            notificationClient: notifications
        )

        let snapshot = try await engine.deleteAllData(preferences: .defaults)

        #expect(snapshot.pets.isEmpty)
        let notificationState = await notifications.recordedState()
        #expect(Set(notificationState.removedDelivered.flatMap { $0 }) == [
            decodedAppIdentifier,
            malformedAppIdentifier
        ])
        #expect(notificationState.delivered.map(\.identifier) == [foreignIdentifier])
    }

    @Test("Care reminders use the first local ten AM not before the care boundary across DST")
    func userSafeReminderTimeAcrossDST() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))

        let springBoundary = try date(
            year: 2026,
            month: 3,
            day: 8,
            hour: 0,
            calendar: calendar
        )
        let springFire = try #require(LaundryEngine.userSafeReminderFireDate(
            dueDate: springBoundary,
            referenceDate: springBoundary.addingTimeInterval(-1),
            calendar: calendar
        ))
        let springComponents = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: springFire
        )
        #expect(springComponents.year == 2026)
        #expect(springComponents.month == 3)
        #expect(springComponents.day == 8)
        #expect(springComponents.hour == 10)
        #expect(springComponents.minute == 0)

        let lateBoundary = try date(
            year: 2026,
            month: 11,
            day: 1,
            hour: 23,
            calendar: calendar
        )
        let lateFire = try #require(LaundryEngine.userSafeReminderFireDate(
            dueDate: lateBoundary,
            referenceDate: lateBoundary.addingTimeInterval(-1),
            calendar: calendar
        ))
        let lateComponents = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: lateFire
        )
        #expect(lateComponents.year == 2026)
        #expect(lateComponents.month == 11)
        #expect(lateComponents.day == 2)
        #expect(lateComponents.hour == 10)
        #expect(lateComponents.minute == 0)
    }

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    private func makeStore() throws -> SwiftDataLaundryStore {
        SwiftDataLaundryStore(modelContainer: try ModelContainerFactory.makeInMemory())
    }

    private func makeTimedFixture(
        name: String
    ) throws -> (pet: LaundryDomain.Pet, routine: LaundryDomain.LaundryRoutine) {
        let routine = try LaundryDomain.LaundryRoutine.preset(
            .washDry,
            recurrence: .everyDays(1),
            washDuration: 60,
            dryDuration: 60
        )
        let pet = try LaundryDomain.Pet(
            name: name,
            createdAt: startDate,
            defaultRoutineID: routine.id
        )
        return (pet, routine)
    }

    private func makeManualFixture(
        name: String
    ) throws -> (pet: LaundryDomain.Pet, routine: LaundryDomain.LaundryRoutine) {
        let routine = try LaundryDomain.LaundryRoutine(
            name: "One gentle step",
            steps: [try LaundryDomain.RoutineStep(kind: .putAway, behavior: .manual)],
            recurrence: .everyDays(1)
        )
        let pet = try LaundryDomain.Pet(
            name: name,
            createdAt: startDate,
            defaultRoutineID: routine.id
        )
        return (pet, routine)
    }

    private func duePayload(petID: UUID) -> NotificationPayload {
        NotificationPayload(
            kind: .dueReminder,
            petID: petID,
            dueStateToken: "test-state"
        )
    }

    private func date(
        year: Int,
        month: Int,
        day: Int,
        hour: Int,
        calendar: Calendar
    ) throws -> Date {
        try #require(calendar.date(from: DateComponents(
            year: year,
            month: month,
            day: day,
            hour: hour
        )))
    }
}

private final class LockedTestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var date: Date

    init(_ date: Date) {
        self.date = date
    }

    func now() -> Date {
        lock.withLock { date }
    }

    func set(_ date: Date) {
        lock.withLock { self.date = date }
    }
}

private actor BlockingFirstScheduleNotificationClient: NotificationClient {
    private var pending: [PendingNotificationRequest] = []
    private var attempts = 0
    private var firstScheduleWaiters: [CheckedContinuation<Void, Never>] = []
    private var firstScheduleRelease: CheckedContinuation<Void, Never>?

    func authorizationSnapshot() async -> NotificationAuthorizationSnapshot {
        .authorized
    }

    func requestAuthorization() async throws -> NotificationAuthorizationSnapshot {
        .authorized
    }

    func registerCategories() async {}

    func pendingRequests() async -> [PendingNotificationRequest] {
        pending
    }

    func deliveredRequests() async -> [DeliveredNotificationRequest] {
        []
    }

    func schedule(_ notification: ScheduledNotification) async throws {
        attempts += 1
        if attempts == 1 {
            let waiters = firstScheduleWaiters
            firstScheduleWaiters.removeAll()
            waiters.forEach { $0.resume() }
            await withCheckedContinuation { continuation in
                firstScheduleRelease = continuation
            }
        }
        pending.removeAll { $0.identifier == notification.identifier }
        pending.append(
            PendingNotificationRequest(
                identifier: notification.identifier,
                signature: notification.signature
            )
        )
    }

    func removePendingRequests(withIdentifiers identifiers: [String]) async {
        let identifiers = Set(identifiers)
        pending.removeAll { identifiers.contains($0.identifier) }
    }

    func removeDeliveredRequests(withIdentifiers identifiers: [String]) async {}

    func waitForFirstSchedule() async {
        if attempts > 0 { return }
        await withCheckedContinuation { continuation in
            firstScheduleWaiters.append(continuation)
        }
    }

    func releaseFirstSchedule() {
        firstScheduleRelease?.resume()
        firstScheduleRelease = nil
    }

    func scheduleAttemptCount() -> Int {
        attempts
    }
}

private enum SnapshotReadFault: Error {
    case snapshotReadFailed
}

private actor SnapshotReadFaultLaundryStore: LaundryStore {
    private let base: any LaundryStore
    private var failNextPetList = false

    init(base: any LaundryStore) {
        self.base = base
    }

    func fetchPets() async throws -> [LaundryDomain.Pet] {
        if failNextPetList {
            failNextPetList = false
            throw SnapshotReadFault.snapshotReadFailed
        }
        return try await base.fetchPets()
    }

    func fetchPet(id: UUID) async throws -> LaundryDomain.Pet? {
        try await base.fetchPet(id: id)
    }

    func createPet(
        _ pet: LaundryDomain.Pet,
        routine: LaundryDomain.LaundryRoutine
    ) async throws -> LaundryDomain.Pet {
        let created = try await base.createPet(pet, routine: routine)
        failNextPetList = true
        return created
    }

    func updatePet(_ pet: LaundryDomain.Pet) async throws -> LaundryDomain.Pet {
        try await base.updatePet(pet)
    }

    func updatePet(
        _ pet: LaundryDomain.Pet,
        routine: LaundryDomain.LaundryRoutine,
        at now: Date
    ) async throws -> LaundryDomain.Pet {
        try await base.updatePet(pet, routine: routine, at: now)
    }

    func deletePet(id: UUID) async throws {
        try await base.deletePet(id: id)
    }

    func deleteAllData() async throws {
        try await base.deleteAllData()
    }

    func fetchRoutines(petID: UUID) async throws -> [LaundryDomain.LaundryRoutine] {
        try await base.fetchRoutines(petID: petID)
    }

    func fetchRoutine(id: UUID) async throws -> LaundryDomain.LaundryRoutine? {
        try await base.fetchRoutine(id: id)
    }

    func saveRoutine(
        _ routine: LaundryDomain.LaundryRoutine,
        petID: UUID,
        makeDefault: Bool,
        at now: Date
    ) async throws -> LaundryDomain.LaundryRoutine {
        try await base.saveRoutine(
            routine,
            petID: petID,
            makeDefault: makeDefault,
            at: now
        )
    }

    func fetchCycles(petID: UUID) async throws -> [LaundryDomain.LaundryCycle] {
        try await base.fetchCycles(petID: petID)
    }

    func fetchCycle(id: UUID) async throws -> LaundryDomain.LaundryCycle? {
        try await base.fetchCycle(id: id)
    }

    func fetchActiveCycles() async throws -> [LaundryDomain.LaundryCycle] {
        try await base.fetchActiveCycles()
    }

    func fetchActiveCycle(petID: UUID) async throws -> LaundryDomain.LaundryCycle? {
        try await base.fetchActiveCycle(petID: petID)
    }

    func startCycle(
        petID: UUID,
        routineID: UUID,
        at now: Date
    ) async throws -> LaundryDomain.CycleTransition {
        try await base.startCycle(petID: petID, routineID: routineID, at: now)
    }

    func apply(
        _ command: LaundryDomain.CycleCommand,
        to cycleID: UUID,
        expectedRevision: Int?,
        at now: Date
    ) async throws -> LaundryDomain.CycleTransition {
        try await base.apply(
            command,
            to: cycleID,
            expectedRevision: expectedRevision,
            at: now
        )
    }

    func reconcileActiveCycles(
        at now: Date
    ) async throws -> [LaundryDomain.CycleTransition] {
        try await base.reconcileActiveCycles(at: now)
    }

    func fetchEvents(cycleID: UUID) async throws -> [LaundryDomain.CycleEvent] {
        try await base.fetchEvents(cycleID: cycleID)
    }

    func historySummary(petID: UUID) async throws -> LaundryDomain.HistorySummary {
        try await base.historySummary(petID: petID)
    }
}
