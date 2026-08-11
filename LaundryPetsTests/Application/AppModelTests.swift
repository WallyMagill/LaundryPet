import Foundation
import SwiftData
import Testing
@testable import LaundryPets

@MainActor
@Suite("App model behavior")
struct AppModelTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("The next wake uses the earliest active timer deadline")
    func nextWakeUsesEarliestTimerDeadline() throws {
        let later = now.addingTimeInterval(120)
        let earlier = now.addingTimeInterval(60)
        let snapshot = try applicationSnapshot(pets: [
            petSnapshot(name: "Sheets", timerDeadline: later),
            petSnapshot(name: "Towels", timerDeadline: earlier)
        ])

        #expect(AppModel.nextWakeDate(in: snapshot) == earlier)
    }

    @Test("The next wake uses the earliest care due boundary")
    func nextWakeUsesEarliestDueBoundary() throws {
        let later = now.addingTimeInterval(90)
        let earlier = now.addingTimeInterval(40)
        let snapshot = try applicationSnapshot(pets: [
            petSnapshot(name: "Sheets", nextDueDate: later),
            petSnapshot(name: "Towels", nextDueDate: earlier)
        ])

        #expect(AppModel.nextWakeDate(in: snapshot) == earlier)
    }

    @Test("Celebration expires exactly fifteen minutes after completion")
    func nextWakeUsesCelebrationExpiry() throws {
        let completedAt = now.addingTimeInterval(-14 * 60)
        let celebrationExpiry = completedAt.addingTimeInterval(15 * 60)
        let snapshot = try applicationSnapshot(pets: [
            petSnapshot(
                name: "Towels",
                nextDueDate: now.addingTimeInterval(120),
                lastCompletedAt: completedAt
            )
        ])

        #expect(AppModel.nextWakeDate(in: snapshot) == celebrationExpiry)
    }

    @Test("History starts timed steps at stepStarted and manual steps at stepReady")
    func historyUsesBehaviorSpecificStartEvents() throws {
        let model = try makeModel(settingsStore: AppModelStaticSettingsStore())
        let timedStep = try LaundryDomain.RoutineStep(
            kind: .wash,
            behavior: .timed(duration: 60)
        )
        let manualStep = try LaundryDomain.RoutineStep(
            kind: .putAway,
            behavior: .manual
        )
        let routine = try LaundryDomain.LaundryRoutine(
            name: "Care",
            steps: [timedStep, manualStep],
            recurrence: .asNeeded
        )
        let petID = UUID()
        let cycleID = UUID()
        let cycleStartedAt = now.addingTimeInterval(-300)
        let timedReadyAt = cycleStartedAt.addingTimeInterval(1)
        let timedStartedAt = cycleStartedAt.addingTimeInterval(20)
        let timedEndedAt = cycleStartedAt.addingTimeInterval(80)
        let manualReadyAt = cycleStartedAt.addingTimeInterval(81)
        let completedAt = cycleStartedAt.addingTimeInterval(100)
        let cycle = try LaundryDomain.LaundryCycle(
            id: cycleID,
            petID: petID,
            routineSnapshot: LaundryDomain.RoutineSnapshot(routine: routine),
            status: .completed,
            phase: nil,
            revision: 5,
            lastEventSequence: 7,
            startedAt: cycleStartedAt,
            updatedAt: completedAt,
            completedAt: completedAt
        )
        let pet = try LaundryDomain.Pet(
            id: petID,
            name: "Tumble",
            createdAt: cycleStartedAt.addingTimeInterval(-1_000),
            responsibility: .category(.towels),
            defaultRoutineID: routine.id,
            lastCompletedAt: completedAt,
            completedCycleCount: 1,
            currentStreak: 1,
            longestStreak: 1
        )
        let events = [
            event(.cycleStarted, cycleID: cycleID, petID: petID, sequence: 1, at: cycleStartedAt),
            event(.stepReady, cycleID: cycleID, petID: petID, sequence: 2, at: timedReadyAt, stepIndex: 0),
            event(.stepStarted, cycleID: cycleID, petID: petID, sequence: 3, at: timedStartedAt, stepIndex: 0),
            event(.stepCompleted, cycleID: cycleID, petID: petID, sequence: 4, at: timedEndedAt, stepIndex: 0),
            event(.stepReady, cycleID: cycleID, petID: petID, sequence: 5, at: manualReadyAt, stepIndex: 1),
            event(.stepCompleted, cycleID: cycleID, petID: petID, sequence: 6, at: completedAt, stepIndex: 1),
            event(.cycleCompleted, cycleID: cycleID, petID: petID, sequence: 7, at: completedAt)
        ]
        model.applicationSnapshot = applicationSnapshot(pets: [LaundryPetSnapshot(
            pet: pet,
            routine: routine,
            activeCycle: nil,
            cycles: [cycle],
            events: events,
            history: history(totalCompleted: 1, lastCompletedAt: completedAt),
            careState: .content,
            nextDueDate: nil
        )])

        let steps = try #require(model.historyPresentation.entries.first?.steps)
        #expect(steps.count == 2)
        #expect(steps[0].startedAt == timedStartedAt)
        #expect(steps[0].startedAt != timedReadyAt)
        #expect(steps[1].startedAt == manualReadyAt)
    }

    @Test("A failed settings save does not publish speculative preferences")
    func failedSettingsSaveLeavesPreferencesUnchanged() async throws {
        let initial = AppPreferences(
            hapticsEnabled: true,
            hasCompletedOnboarding: true
        )
        let settingsStore = AppModelFailingSettingsStore(preferences: initial)
        let model = try makeModel(settingsStore: settingsStore)
        model.preferences = initial

        await #expect(throws: AppModelTestError.saveFailed) {
            try await model.applySettingsChange(.hapticsEnabled(false))
        }

        #expect(model.preferences == initial)
        #expect(model.preferences.hapticsEnabled)
    }

    @Test("Overlapping settings changes reject the later write without regression")
    func overlappingSettingsChangesAreRejected() async throws {
        let initial = AppPreferences(hasCompletedOnboarding: true)
        let settingsStore = AppModelBlockingSettingsStore(preferences: initial)
        let model = try makeModel(settingsStore: settingsStore)
        model.preferences = initial

        let firstChange = Task { @MainActor in
            try await model.applySettingsChange(.hapticsEnabled(false))
        }
        await settingsStore.waitUntilSaveBegins()

        await #expect(throws: AppModelError.settingsChangeInProgress) {
            try await model.applySettingsChange(.notificationSoundsEnabled(false))
        }

        await settingsStore.releaseSave()
        try await firstChange.value
        let persisted = await settingsStore.persistedPreferences()

        #expect(!model.preferences.hapticsEnabled)
        #expect(model.preferences.notificationSoundsEnabled)
        #expect(!persisted.hapticsEnabled)
        #expect(persisted.notificationSoundsEnabled)
        #expect(await settingsStore.saveCount() == 1)
    }

    @Test("A lifecycle refresh read failure replaces ready UI with recovery")
    func refreshReadFailureEntersRecovery() async throws {
        let baseStore = try makeStore()
        let routine = try LaundryDomain.LaundryRoutine(
            name: "As needed",
            steps: [try LaundryDomain.RoutineStep(kind: .putAway, behavior: .manual)],
            recurrence: .asNeeded
        )
        let pet = try LaundryDomain.Pet(
            name: "Tumble",
            createdAt: now,
            defaultRoutineID: routine.id
        )
        try await baseStore.createPet(pet, routine: routine)
        let faultingStore = AppModelReadFaultLaundryStore(base: baseStore)
        let model = try makeModel(
            settingsStore: AppModelStaticSettingsStore(
                preferences: AppPreferences(hasCompletedOnboarding: true)
            ),
            store: faultingStore
        )

        await model.bootstrap()
        #expect(model.loadState == .ready)
        #expect(model.applicationSnapshot?.pets.map(\.pet.id) == [pet.id])

        await faultingStore.failPetListReads()
        await model.refresh()

        guard case let .failed(message) = model.loadState else {
            Issue.record("A failed refresh must replace ready state with recovery")
            return
        }
        #expect(!message.isEmpty)
        #expect(model.errorMessage == nil)
    }

    @Test("A lifecycle refresh cannot bypass bootstrap recovery")
    func refreshCannotBypassBootstrapRecovery() async throws {
        let model = try makeModel(settingsStore: AppModelCorruptSettingsStore())

        await model.bootstrap()
        guard case .failed = model.loadState else {
            Issue.record("A corrupt settings load must enter recovery")
            return
        }
        #expect(model.canResetSettingsForRecovery)
        #expect(model.applicationSnapshot == nil)

        await model.refresh()

        guard case .failed = model.loadState else {
            Issue.record("A lifecycle refresh must preserve bootstrap recovery")
            return
        }
        #expect(model.canResetSettingsForRecovery)
        #expect(model.applicationSnapshot == nil)
    }

    @Test("Settings expose only the external links injected at composition")
    func settingsPresentationMapsExternalLinks() throws {
        let defaultModel = try makeModel(
            settingsStore: AppModelStaticSettingsStore()
        )
        #expect(defaultModel.settingsPresentation.privacyPolicyURL == nil)
        #expect(defaultModel.settingsPresentation.supportURL == nil)

        let privacyURL = try #require(URL(
            string: "https://privacy.example.invalid/laundry-pets"
        ))
        let supportURL = try #require(URL(
            string: "https://support.example.invalid/laundry-pets"
        ))
        let configuredModel = try makeModel(
            settingsStore: AppModelStaticSettingsStore(),
            externalLinks: AppExternalLinks(
                privacyPolicyURL: privacyURL,
                supportURL: supportURL
            )
        )

        #expect(configuredModel.settingsPresentation.privacyPolicyURL == privacyURL)
        #expect(configuredModel.settingsPresentation.supportURL == supportURL)
    }

    private func makeModel(
        settingsStore: any SettingsStore,
        store: (any LaundryStore)? = nil,
        externalLinks: AppExternalLinks = AppExternalLinks()
    ) throws -> AppModel {
        let laundryStore = try store ?? makeStore()
        let engine = LaundryEngine(
            store: laundryStore,
            clock: .constant(now),
            calendar: .gregorianUTC,
            reminderCalendar: utcCalendar,
            notificationClient: UITestingNotificationClient()
        )
        return AppModel(
            engine: engine,
            settingsStore: settingsStore,
            haptics: NoopHapticsClient(),
            externalLinks: externalLinks
        )
    }

    private func applicationSnapshot(
        pets: [LaundryPetSnapshot]
    ) -> LaundryApplicationSnapshot {
        LaundryApplicationSnapshot(
            generation: 1,
            generatedAt: now,
            pets: pets,
            notificationAuthorization: .notDetermined,
            notificationSync: .synchronized
        )
    }

    private func petSnapshot(
        name: String,
        timerDeadline: Date? = nil,
        nextDueDate: Date? = nil,
        lastCompletedAt: Date? = nil
    ) throws -> LaundryPetSnapshot {
        let routine = try LaundryDomain.LaundryRoutine(
            name: "Care",
            steps: [try LaundryDomain.RoutineStep(
                kind: .wash,
                behavior: .timed(duration: 60)
            )],
            recurrence: .asNeeded
        )
        let petID = UUID()
        let cycle: LaundryDomain.LaundryCycle?
        let cycleID = timerDeadline.map { _ in UUID() }
        if let timerDeadline, let cycleID {
            let startedAt = min(now, timerDeadline.addingTimeInterval(-60))
            cycle = try LaundryDomain.LaundryCycle(
                id: cycleID,
                petID: petID,
                routineSnapshot: LaundryDomain.RoutineSnapshot(routine: routine),
                status: .active,
                phase: .timing(
                    stepIndex: 0,
                    startedAt: startedAt,
                    deadline: timerDeadline
                ),
                revision: 2,
                lastEventSequence: 3,
                startedAt: startedAt,
                updatedAt: startedAt
            )
        } else {
            cycle = nil
        }
        let pet = try LaundryDomain.Pet(
            id: petID,
            name: name,
            createdAt: now.addingTimeInterval(-10_000),
            responsibility: .category(.everydayClothes),
            defaultRoutineID: routine.id,
            activeCycleID: cycleID,
            lastCompletedAt: lastCompletedAt,
            completedCycleCount: lastCompletedAt == nil ? 0 : 1,
            currentStreak: lastCompletedAt == nil ? 0 : 1,
            longestStreak: lastCompletedAt == nil ? 0 : 1
        )
        return LaundryPetSnapshot(
            pet: pet,
            routine: routine,
            activeCycle: cycle,
            cycles: cycle.map { [$0] } ?? [],
            events: [],
            history: history(
                totalCompleted: lastCompletedAt == nil ? 0 : 1,
                lastCompletedAt: lastCompletedAt
            ),
            careState: cycle == nil ? .content : .inProgress,
            nextDueDate: nextDueDate
        )
    }

    private func event(
        _ kind: LaundryDomain.CycleEventKind,
        cycleID: UUID,
        petID: UUID,
        sequence: Int,
        at date: Date,
        stepIndex: Int? = nil
    ) -> LaundryDomain.CycleEvent {
        LaundryDomain.CycleEvent(
            cycleID: cycleID,
            petID: petID,
            kind: kind,
            sequence: sequence,
            occurredAt: date,
            stepIndex: stepIndex
        )
    }

    private func history(
        totalCompleted: Int,
        lastCompletedAt: Date?
    ) -> LaundryDomain.HistorySummary {
        LaundryDomain.HistorySummary(
            totalCompleted: totalCompleted,
            currentStreak: totalCompleted,
            longestStreak: totalCompleted,
            averageCycleDuration: nil,
            lastCompletedAt: lastCompletedAt
        )
    }

    private func makeStore() throws -> SwiftDataLaundryStore {
        SwiftDataLaundryStore(modelContainer: try ModelContainerFactory.makeInMemory())
    }

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }
}

private enum AppModelTestError: Error, Equatable {
    case saveFailed
    case readFailed
}

private actor AppModelStaticSettingsStore: SettingsStore {
    private var preferences: AppPreferences

    init(preferences: AppPreferences = .defaults) {
        self.preferences = preferences
    }

    func load() async throws -> AppPreferences {
        preferences
    }

    func save(_ preferences: AppPreferences) async throws {
        self.preferences = preferences
    }

    func reset() async {
        preferences = .defaults
    }
}

private actor AppModelFailingSettingsStore: SettingsStore {
    private let preferences: AppPreferences

    init(preferences: AppPreferences) {
        self.preferences = preferences
    }

    func load() async throws -> AppPreferences {
        preferences
    }

    func save(_ preferences: AppPreferences) async throws {
        throw AppModelTestError.saveFailed
    }

    func reset() async {}
}

private actor AppModelCorruptSettingsStore: SettingsStore {
    func load() async throws -> AppPreferences {
        throw SettingsStoreError.corruptPreferences
    }

    func save(_ preferences: AppPreferences) async throws {}

    func reset() async {}
}

private actor AppModelBlockingSettingsStore: SettingsStore {
    private var preferences: AppPreferences
    private var saves = 0
    private var saveContinuation: CheckedContinuation<Void, Never>?
    private var saveStartWaiters: [CheckedContinuation<Void, Never>] = []

    init(preferences: AppPreferences) {
        self.preferences = preferences
    }

    func load() async throws -> AppPreferences {
        preferences
    }

    func save(_ preferences: AppPreferences) async throws {
        saves += 1
        await withCheckedContinuation { continuation in
            saveContinuation = continuation
            let waiters = saveStartWaiters
            saveStartWaiters.removeAll()
            waiters.forEach { $0.resume() }
        }
        self.preferences = preferences
    }

    func reset() async {
        preferences = .defaults
    }

    func waitUntilSaveBegins() async {
        if saveContinuation != nil { return }
        await withCheckedContinuation { continuation in
            saveStartWaiters.append(continuation)
        }
    }

    func releaseSave() {
        saveContinuation?.resume()
        saveContinuation = nil
    }

    func persistedPreferences() -> AppPreferences {
        preferences
    }

    func saveCount() -> Int {
        saves
    }
}

private actor AppModelReadFaultLaundryStore: LaundryStore {
    private let base: any LaundryStore
    private var shouldFailPetListReads = false

    init(base: any LaundryStore) {
        self.base = base
    }

    func failPetListReads() {
        shouldFailPetListReads = true
    }

    func fetchPets() async throws -> [LaundryDomain.Pet] {
        if shouldFailPetListReads {
            throw AppModelTestError.readFailed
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
        try await base.createPet(pet, routine: routine)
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
