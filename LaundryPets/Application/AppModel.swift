import Foundation
import Observation
import OSLog

enum AppTab: Hashable, Sendable {
    case home
    case history
    case settings
}

enum AppLoadState: Equatable, Sendable {
    case loading
    case ready
    case failed(message: String)
}

enum AppSheet: Identifiable, Equatable, Sendable {
    case addPet
    case editPet(UUID)
    case managePets
    case historyDetail(UUID)

    var id: String {
        switch self {
        case .addPet:
            "add-pet"
        case let .editPet(id):
            "edit-pet-\(id.uuidString)"
        case .managePets:
            "manage-pets"
        case let .historyDetail(id):
            "history-\(id.uuidString)"
        }
    }
}

@MainActor
@Observable
final class AppModel {
    private static let logger = Logger(
        subsystem: "dev.waltermagill.LaundryPets",
        category: "Application"
    )

    private let engine: LaundryEngine
    private let settingsStore: any SettingsStore
    private let haptics: any HapticsClient
    private let wakeScheduler: WakeScheduler
    let externalLinks: AppExternalLinks
    #if DEBUG
    private var initialTab: AppTab?
    private var seedScenario: AppSeedScenario?
    #endif
    private var deadlineTask: Task<Void, Never>?
    private var settingsOperationInProgress = false
    private var refreshTask: Task<LaundryApplicationSnapshot, Error>?
    private var refreshTaskID: UUID?
    private var lastNotificationWarning: String?

    var loadState: AppLoadState = .loading
    var preferences: AppPreferences = .defaults
    var applicationSnapshot: LaundryApplicationSnapshot?
    var selectedPetID: UUID?
    var selectedTab: AppTab = .home
    var presentedSheet: AppSheet?
    var errorMessage: String?
    var isWorking: Bool = false
    var homeProgressMessage: String?
    var homeAnnouncement: HomeAnnouncementPresentation?
    var canResetSettingsForRecovery = false

    init(
        engine: LaundryEngine,
        settingsStore: any SettingsStore,
        haptics: any HapticsClient,
        wakeScheduler: WakeScheduler = .live,
        externalLinks: AppExternalLinks = AppExternalLinks()
    ) {
        self.engine = engine
        self.settingsStore = settingsStore
        self.haptics = haptics
        self.wakeScheduler = wakeScheduler
        self.externalLinks = externalLinks
    }

    func bootstrap() async {
        loadState = .loading
        canResetSettingsForRecovery = false
        do {
            preferences = try await settingsStore.load()
            var snapshot = try await engine.bootstrap(preferences: preferences)
            #if DEBUG
            if snapshot.pets.isEmpty, let seedScenario {
                snapshot = try await seed(seedScenario)
                var updatedPreferences = preferences
                updatedPreferences.hasCompletedOnboarding = true
                try await settingsStore.save(updatedPreferences)
                preferences = updatedPreferences
            }
            #endif
            if !snapshot.pets.isEmpty, !preferences.hasCompletedOnboarding {
                var updatedPreferences = preferences
                updatedPreferences.hasCompletedOnboarding = true
                try await settingsStore.save(updatedPreferences)
                preferences = updatedPreferences
            }
            apply(snapshot)
            #if DEBUG
            if let initialTab {
                selectedTab = initialTab
            }
            #endif
            loadState = .ready
        } catch {
            Self.logger.error("Bootstrap failed: \(String(reflecting: error), privacy: .public)")
            canResetSettingsForRecovery = error is SettingsStoreError
            loadState = .failed(message: friendlyMessage(for: error))
        }
    }

    func refresh() async {
        guard loadState == .ready else { return }

        let requestID: UUID
        let task: Task<LaundryApplicationSnapshot, Error>
        if let activeTask = refreshTask, let activeID = refreshTaskID {
            requestID = activeID
            task = activeTask
        } else {
            requestID = UUID()
            let currentPreferences = preferences
            task = Task {
                try await engine.refresh(preferences: currentPreferences)
            }
            refreshTaskID = requestID
            refreshTask = task
        }

        defer {
            if refreshTaskID == requestID {
                refreshTask = nil
                refreshTaskID = nil
            }
        }

        do {
            if apply(try await task.value) {
                loadState = .ready
            }
        } catch is CancellationError {
            return
        } catch {
            Self.logger.error("Refresh failed: \(String(reflecting: error), privacy: .public)")
            errorMessage = nil
            loadState = .failed(message: friendlyMessage(for: error))
        }
    }

    func retryBootstrap() {
        Task { await bootstrap() }
    }

    func setUpLater() {
        Task {
            do {
                var updatedPreferences = preferences
                updatedPreferences.hasCompletedOnboarding = true
                try await settingsStore.save(updatedPreferences)
                preferences = updatedPreferences
            } catch {
                errorMessage = friendlyMessage(for: error)
            }
        }
    }

    func resetSettingsForRecovery() {
        Task {
            await settingsStore.reset()
            canResetSettingsForRecovery = false
            await bootstrap()
        }
    }

    func requestNotificationsForOnboarding() async throws -> OnboardingNotificationPermission {
        let snapshot = try await engine.requestNotificationAuthorization()
        return onboardingPermission(snapshot.status)
    }

    func completeOnboarding(_ draft: OnboardingDraft) async throws {
        try await createPet(from: draft.pet)
        var updatedPreferences = preferences
        updatedPreferences.hasCompletedOnboarding = true
        updatedPreferences.notificationsEnabled = draft.wantsNotifications
        do {
            try await settingsStore.save(updatedPreferences)
        } catch {
            Self.logger.error(
                "Companion was created, but onboarding preferences failed: \(String(reflecting: error), privacy: .public)"
            )
            errorMessage = String(localized: "Your companion is safe, but those preferences could not be saved. You can adjust them in Settings.")
            return
        }
        preferences = updatedPreferences
        do {
            apply(try await engine.refresh(preferences: updatedPreferences))
        } catch {
            enterRecovery(
                AppModelError.settingsSavedButRefreshUnavailable,
                diagnosticError: error
            )
        }
    }

    func createPet(from draft: PetEditorDraft) async throws {
        let normalized = draft.normalized()
        guard normalized.isValid else {
            throw AppModelError.invalidDraft(normalized.validationMessages.joined(separator: " "))
        }
        let now = await engine.currentDate()
        let routineID = UUID()
        let routine = try domainRoutine(
            from: normalized.routine,
            id: routineID,
            recurrence: recurrence(from: normalized.cadence)
        )
        let pet = try LaundryDomain.Pet(
            name: normalized.companionName,
            createdAt: now,
            responsibility: responsibility(from: normalized),
            characterID: "tumble",
            defaultRoutineID: routineID
        )
        do {
            apply(try await engine.createPet(pet, routine: routine, preferences: preferences))
        } catch {
            handleMutationFailure(error)
            throw error
        }
        selectedPetID = pet.id
        haptics.play(.stepCompleted, preferences: preferences)
    }

    func updatePet(id: UUID, from draft: PetEditorDraft) async throws {
        guard let existing = petSnapshot(id: id) else {
            throw LaundryDomain.Error.petNotFound(id)
        }
        let normalized = draft.normalized()
        guard normalized.isValid else {
            throw AppModelError.invalidDraft(normalized.validationMessages.joined(separator: " "))
        }
        let routine = try domainRoutine(
            from: normalized.routine,
            id: existing.routine.id,
            recurrence: recurrence(from: normalized.cadence)
        )
        let pet = try LaundryDomain.Pet(
            id: existing.pet.id,
            name: normalized.companionName,
            createdAt: existing.pet.createdAt,
            careAnchorDate: existing.pet.careAnchorDate,
            responsibility: responsibility(from: normalized),
            characterID: existing.pet.characterID,
            defaultRoutineID: routine.id,
            activeCycleID: existing.pet.activeCycleID,
            lastCompletedAt: existing.pet.lastCompletedAt,
            completedCycleCount: existing.pet.completedCycleCount,
            currentStreak: existing.pet.currentStreak,
            longestStreak: existing.pet.longestStreak
        )
        do {
            apply(try await engine.updatePet(pet, routine: routine, preferences: preferences))
        } catch {
            handleMutationFailure(error)
            throw error
        }
        haptics.play(.selection, preferences: preferences)
    }

    func deletePet(id: UUID) async throws {
        guard petSnapshot(id: id)?.activeCycle == nil else {
            throw AppModelError.activeCycleMustEnd
        }
        do {
            apply(try await engine.deletePet(id: id, preferences: preferences))
        } catch {
            handleMutationFailure(error)
            throw error
        }
        if selectedPetID == id {
            selectedPetID = applicationSnapshot?.pets.first?.pet.id
        }
    }

    func performHomePrimaryAction(_ kind: HomePrimaryActionKind) {
        guard !isWorking, let pet = selectedPetSnapshot else { return }
        switch kind {
        case .startCycle:
            homeProgressMessage = String(localized: "Starting laundry")
        case .advanceCycle:
            homeProgressMessage = String(localized: "Updating the laundry step")
        case .completeCycle:
            homeProgressMessage = String(localized: "Finishing this cycle")
        }
        isWorking = true
        let oldCompletedCount = pet.history.totalCompleted

        Task {
            defer { finishHomeOperation() }
            do {
                let updated: LaundryApplicationSnapshot
                switch kind {
                case .startCycle:
                    updated = try await engine.startCycle(
                        petID: pet.pet.id,
                        preferences: preferences
                    )
                    haptics.play(.cycleStarted, preferences: preferences)
                case .advanceCycle, .completeCycle:
                    guard let cycle = pet.activeCycle else { return }
                    updated = try await engine.primaryAction(
                        cycleID: cycle.id,
                        expectedRevision: cycle.revision,
                        preferences: preferences
                    )
                    let newCount = updated.pets.first(where: { $0.pet.id == pet.pet.id })?
                        .history.totalCompleted ?? oldCompletedCount
                    haptics.play(
                        newCount > oldCompletedCount ? .cycleCompleted : .stepCompleted,
                        preferences: preferences
                    )
                }
                apply(updated)
                announceCurrentHomeStatus()
            } catch {
                handleMutationFailure(error)
            }
        }
    }

    func addTenMinutes() {
        guard !isWorking, let cycle = selectedPetSnapshot?.activeCycle else { return }
        homeProgressMessage = String(localized: "Adding ten minutes")
        isWorking = true
        Task {
            defer { finishHomeOperation() }
            do {
                apply(try await engine.addTime(
                    to: cycle.id,
                    expectedRevision: cycle.revision,
                    duration: 10 * 60,
                    preferences: preferences
                ))
                haptics.play(.selection, preferences: preferences)
                homeAnnouncement = HomeAnnouncementPresentation(
                    id: UUID(),
                    message: String(localized: "Ten minutes added.")
                )
            } catch {
                handleMutationFailure(error)
            }
        }
    }

    func cancelSelectedCycle() {
        guard !isWorking, let cycle = selectedPetSnapshot?.activeCycle else { return }
        homeProgressMessage = String(localized: "Ending this cycle")
        isWorking = true
        Task {
            defer { finishHomeOperation() }
            do {
                apply(try await engine.cancelCycle(
                    id: cycle.id,
                    expectedRevision: cycle.revision,
                    preferences: preferences
                ))
                homeAnnouncement = HomeAnnouncementPresentation(
                    id: UUID(),
                    message: String(localized: "Cycle ended. Progress is saved in History.")
                )
            } catch {
                handleMutationFailure(error)
            }
        }
    }

    private func announceCurrentHomeStatus() {
        let presentation = homePresentation
        homeAnnouncement = HomeAnnouncementPresentation(
            id: UUID(),
            message: String(localized: "\(presentation.statusTitle). \(presentation.statusDetail)")
        )
    }

    private func finishHomeOperation() {
        homeProgressMessage = nil
        isWorking = false
    }

    func applySettingsChange(_ change: SettingsChange) async throws {
        guard !settingsOperationInProgress else {
            throw AppModelError.settingsChangeInProgress
        }
        settingsOperationInProgress = true
        defer { settingsOperationInProgress = false }

        var updatedPreferences = preferences
        switch change {
        case let .notificationsEnabled(isEnabled):
            if isEnabled,
               applicationSnapshot?.notificationAuthorization.status == .notDetermined {
                let authorization = try await engine.requestNotificationAuthorization()
                updatedPreferences.notificationsEnabled = authorization.status.canSchedule
            } else {
                updatedPreferences.notificationsEnabled = isEnabled
            }
        case let .notificationSoundsEnabled(isEnabled):
            updatedPreferences.notificationSoundsEnabled = isEnabled
        case let .hapticsEnabled(isEnabled):
            updatedPreferences.hapticsEnabled = isEnabled
        case let .stageCompletionRemindersEnabled(isEnabled):
            updatedPreferences.stageCompletionRemindersEnabled = isEnabled
        case let .careDueRemindersEnabled(isEnabled):
            updatedPreferences.careDueRemindersEnabled = isEnabled
        case let .appearance(appearance):
            updatedPreferences.appearance = appAppearance(from: appearance)
        }
        try await settingsStore.save(updatedPreferences)
        preferences = updatedPreferences
        do {
            apply(try await engine.refresh(preferences: updatedPreferences))
        } catch {
            enterRecovery(
                AppModelError.settingsSavedButRefreshUnavailable,
                diagnosticError: error
            )
            throw AppModelError.settingsSavedButRefreshUnavailable
        }
        haptics.play(.selection, preferences: updatedPreferences)
    }

    func resetPreferences() async throws {
        guard !settingsOperationInProgress else {
            throw AppModelError.settingsChangeInProgress
        }
        settingsOperationInProgress = true
        defer { settingsOperationInProgress = false }

        var updatedPreferences = AppPreferences.defaults
        updatedPreferences.hasCompletedOnboarding = true
        try await settingsStore.save(updatedPreferences)
        preferences = updatedPreferences
        do {
            apply(try await engine.refresh(preferences: updatedPreferences))
        } catch {
            enterRecovery(
                AppModelError.settingsSavedButRefreshUnavailable,
                diagnosticError: error
            )
            throw AppModelError.settingsSavedButRefreshUnavailable
        }
    }

    func deleteAllData() async throws {
        do {
            apply(try await engine.deleteAllData(preferences: preferences))
        } catch {
            handleMutationFailure(error)
            throw error
        }
        selectedPetID = nil
        selectedTab = .home
    }

    func handleNotification(
        payload: NotificationPayload,
        action: NotificationResponseAction
    ) async {
        do {
            let snapshot = try await engine.handleNotificationAction(
                payload: payload,
                action: action,
                preferences: preferences
            )
            apply(snapshot)
            if snapshot.pets.contains(where: { $0.pet.id == payload.petID }) {
                selectedPetID = payload.petID
                selectedTab = .home
                presentedSheet = nil
            }
        } catch LaundryDomain.Error.staleCycleRevision {
            await refresh()
        } catch {
            if error is LaundryEngineError {
                handleMutationFailure(error)
            } else {
                enterRecovery(error)
            }
        }
    }

    var selectedPetSnapshot: LaundryPetSnapshot? {
        guard let pets = applicationSnapshot?.pets, !pets.isEmpty else { return nil }
        if let selectedPetID,
           let match = pets.first(where: { $0.pet.id == selectedPetID }) {
            return match
        }
        return pets.first
    }

    func petSnapshot(id: UUID) -> LaundryPetSnapshot? {
        applicationSnapshot?.pets.first(where: { $0.pet.id == id })
    }

    @discardableResult
    private func apply(_ snapshot: LaundryApplicationSnapshot) -> Bool {
        if let current = applicationSnapshot,
           snapshot.generation <= current.generation {
            Self.logger.notice(
                "Ignored snapshot generation \(snapshot.generation) after \(current.generation)"
            )
            return false
        }
        applicationSnapshot = snapshot
        if selectedPetID == nil
            || !snapshot.pets.contains(where: { $0.pet.id == selectedPetID }) {
            selectedPetID = snapshot.pets.first?.pet.id
        }
        if let warning = snapshot.notificationSync.warning,
           warning != lastNotificationWarning {
            errorMessage = warning
        }
        lastNotificationWarning = snapshot.notificationSync.warning
        armDeadlineWake()
        return true
    }

    private func armDeadlineWake() {
        deadlineTask?.cancel()
        guard let snapshot = applicationSnapshot,
              let deadline = Self.nextWakeDate(in: snapshot) else {
            deadlineTask = nil
            return
        }
        let scheduler = wakeScheduler
        deadlineTask = Task { [weak self] in
            do {
                try await scheduler.sleep(until: deadline)
                guard !Task.isCancelled else { return }
                await self?.refresh()
            } catch {
                return
            }
        }
    }

}

#if DEBUG
extension AppModel {
    convenience init(
        engine: LaundryEngine,
        settingsStore: any SettingsStore,
        haptics: any HapticsClient,
        wakeScheduler: WakeScheduler = .live,
        externalLinks: AppExternalLinks = AppExternalLinks(),
        initialTab: AppTab?,
        seedScenario: AppSeedScenario?
    ) {
        self.init(
            engine: engine,
            settingsStore: settingsStore,
            haptics: haptics,
            wakeScheduler: wakeScheduler,
            externalLinks: externalLinks
        )
        self.initialTab = initialTab
        self.seedScenario = seedScenario
    }
}
#endif

extension AppModel {
    static func nextWakeDate(in snapshot: LaundryApplicationSnapshot) -> Date? {
        let now = snapshot.generatedAt
        var boundaries: [Date] = []
        boundaries.reserveCapacity(snapshot.pets.count * 3)

        for pet in snapshot.pets {
            if let deadline = pet.activeCycle?.deadline, deadline > now {
                boundaries.append(deadline)
            }
            if pet.activeCycle == nil,
               let nextDueDate = pet.nextDueDate,
               nextDueDate > now {
                boundaries.append(nextDueDate)
            }
            if let lastCompletedAt = pet.pet.lastCompletedAt {
                let celebrationExpiry = lastCompletedAt.addingTimeInterval(15 * 60)
                if celebrationExpiry > now {
                    boundaries.append(celebrationExpiry)
                }
            }
        }

        return boundaries.min()
    }
}

private extension AppModel {
    #if DEBUG
    func seed(_ scenario: AppSeedScenario) async throws -> LaundryApplicationSnapshot {
        let now = await engine.currentDate()

        switch scenario {
        case .settled:
            let routine = try LaundryDomain.LaundryRoutine.preset(
                .washDryPutAway,
                recurrence: .everyDays(7)
            )
            return try await createSeedPet(
                name: "Tumble",
                responsibility: .category(.everydayClothes),
                routine: routine,
                createdAt: now,
                careAnchorDate: now
            )

        case .due:
            let anchor = now.addingTimeInterval(-8 * 24 * 60 * 60)
            let routine = try LaundryDomain.LaundryRoutine.preset(
                .washDryPutAway,
                recurrence: .everyDays(7)
            )
            return try await createSeedPet(
                name: "Tumble",
                responsibility: .category(.towels),
                routine: routine,
                createdAt: anchor,
                careAnchorDate: anchor
            )

        case .timing:
            let routine = try LaundryDomain.LaundryRoutine.preset(
                .washDryPutAway,
                recurrence: .everyDays(7),
                washDuration: 25 * 60,
                dryDuration: 45 * 60
            )
            let created = try await createSeedPet(
                name: "Tumble",
                responsibility: .category(.sheets),
                routine: routine,
                createdAt: now,
                careAnchorDate: now
            )
            guard let petID = created.pets.first?.pet.id else {
                throw LaundryDomain.Error.invariantViolation("Seeded pet was not returned")
            }
            return try await engine.startCycle(petID: petID, preferences: preferences)

#if DEBUG
        case .longContent:
            let textileCare = try LaundryDomain.RoutineStep(
                kind: .custom("Steam-refresh ceremonial textiles"),
                behavior: .timed(duration: 25 * 60)
            )
            let putAway = try LaundryDomain.RoutineStep(kind: .putAway, behavior: .manual)
            let routine = try LaundryDomain.LaundryRoutine(
                name: "Ceremonial Textile Care",
                steps: [textileCare, putAway],
                recurrence: .everyDays(7)
            )
            let created = try await createSeedPet(
                name: "Lumière’s Laundry Constellation",
                responsibility: .category(
                    .custom("Hand-embroidered celebration linens, guest towels, and café aprons")
                ),
                routine: routine,
                createdAt: now,
                careAnchorDate: now
            )
            guard let petID = created.pets.first?.pet.id else {
                throw LaundryDomain.Error.invariantViolation("Seeded pet was not returned")
            }
            return try await engine.startCycle(petID: petID, preferences: preferences)
#endif

        case .cycle, .history:
            return try await seedManualCycle(at: now, completesCycle: scenario == .history)

        case .multiple:
            let firstRoutine = try LaundryDomain.LaundryRoutine.preset(
                .washDryPutAway,
                recurrence: .everyDays(7)
            )
            _ = try await createSeedPet(
                name: "Tumble",
                responsibility: .category(.towels),
                routine: firstRoutine,
                createdAt: now.addingTimeInterval(-1),
                careAnchorDate: now
            )
            let secondRoutine = try LaundryDomain.LaundryRoutine.preset(
                .washHangDryPutAway,
                recurrence: .asNeeded
            )
            return try await createSeedPet(
                name: "Linen",
                responsibility: .category(.sheets),
                routine: secondRoutine,
                createdAt: now,
                careAnchorDate: now
            )
        }
    }

    func seedManualCycle(
        at now: Date,
        completesCycle: Bool
    ) async throws -> LaundryApplicationSnapshot {
        let wash = try LaundryDomain.RoutineStep(kind: .wash, behavior: .manual)
        let putAway = try LaundryDomain.RoutineStep(kind: .putAway, behavior: .manual)
        let routine = try LaundryDomain.LaundryRoutine(
            name: "Quick Care Check",
            steps: [wash, putAway],
            recurrence: .everyDays(7)
        )
        let created = try await createSeedPet(
            name: "Tumble",
            responsibility: .category(.towels),
            routine: routine,
            createdAt: now,
            careAnchorDate: now
        )
        guard let petID = created.pets.first?.pet.id else {
            throw LaundryDomain.Error.invariantViolation("Seeded pet was not returned")
        }
        let active = try await engine.startCycle(petID: petID, preferences: preferences)
        guard let cycle = active.pets.first?.activeCycle else {
            throw LaundryDomain.Error.invariantViolation("Seeded cycle was not returned")
        }
        let readyToFinish = try await engine.primaryAction(
            cycleID: cycle.id,
            expectedRevision: cycle.revision,
            preferences: preferences
        )
        guard completesCycle else { return readyToFinish }
        guard let finalCycle = readyToFinish.pets.first?.activeCycle else {
            throw LaundryDomain.Error.invariantViolation("Advanced seed cycle was not returned")
        }
        return try await engine.primaryAction(
            cycleID: finalCycle.id,
            expectedRevision: finalCycle.revision,
            preferences: preferences
        )
    }

    func createSeedPet(
        name: String,
        responsibility: LaundryDomain.LaundryResponsibility,
        routine: LaundryDomain.LaundryRoutine,
        createdAt: Date,
        careAnchorDate: Date
    ) async throws -> LaundryApplicationSnapshot {
        let pet = try LaundryDomain.Pet(
            name: name,
            createdAt: createdAt,
            careAnchorDate: careAnchorDate,
            responsibility: responsibility,
            characterID: "tumble",
            defaultRoutineID: routine.id
        )
        return try await engine.createPet(pet, routine: routine, preferences: preferences)
    }
    #endif

    func routineTemplate(for draft: RoutineTemplate) -> LaundryDomain.RoutinePreset? {
        switch draft {
        case .washDryPutAway:
            .washDryPutAway
        case .washHangDryPutAway:
            .washHangDryPutAway
        case .washDry:
            .washDry
        case .custom:
            nil
        }
    }

    func onboardingPermission(
        _ status: NotificationAuthorizationStatus
    ) -> OnboardingNotificationPermission {
        switch status {
        case .authorized:
            .authorized
        case .ephemeral:
            .ephemeral
        case .provisional:
            .provisional
        case .notDetermined:
            .notDetermined
        case .denied:
            .denied
        case .unavailable:
            .unavailable
        }
    }

    func appAppearance(from appearance: SettingsAppearance) -> AppAppearancePreference {
        switch appearance {
        case .system:
            .system
        case .light:
            .light
        case .dark:
            .dark
        }
    }

    func friendlyMessage(for error: any Error) -> String {
        if let localized = error as? LocalizedError,
           let description = localized.errorDescription {
            return description
        }
        return String(localized: "Laundry Pets couldn’t save that change. Your existing data is still here; please try again.")
    }

    func handleMutationFailure(_ error: any Error) {
        guard case .committedButSnapshotUnavailable = error as? LaundryEngineError else {
            errorMessage = friendlyMessage(for: error)
            return
        }
        enterRecovery(error)
    }

    func enterRecovery(
        _ userFacingError: any Error,
        diagnosticError: (any Error)? = nil
    ) {
        let diagnostic = diagnosticError ?? userFacingError
        Self.logger.error(
            "Application entered recovery: \(String(reflecting: diagnostic), privacy: .public)"
        )
        errorMessage = nil
        loadState = .failed(message: friendlyMessage(for: userFacingError))
    }
}

enum AppModelError: LocalizedError, Equatable {
    case invalidDraft(String)
    case activeCycleMustEnd
    case settingsChangeInProgress
    case settingsSavedButRefreshUnavailable

    var errorDescription: String? {
        switch self {
        case let .invalidDraft(message):
            message
        case .activeCycleMustEnd:
            String(localized: "Finish or end the active laundry cycle before deleting this companion.")
        case .settingsChangeInProgress:
            String(localized: "Another settings change is still being saved. Please wait a moment.")
        case .settingsSavedButRefreshUnavailable:
            String(localized: "Your settings were saved, but Laundry Pets couldn’t refresh its view. Try again to continue.")
        }
    }
}
