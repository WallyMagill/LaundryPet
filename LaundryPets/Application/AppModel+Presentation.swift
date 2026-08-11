import Foundation
import SwiftUI

extension AppModel {
    var shouldPresentOnboarding: Bool {
        guard loadState == .ready else { return false }
        return !preferences.hasCompletedOnboarding
            && (applicationSnapshot?.pets.isEmpty ?? true)
    }

    var preferredColorScheme: ColorScheme? {
        switch preferences.appearance {
        case .system:
            nil
        case .light:
            .light
        case .dark:
            .dark
        }
    }

    var homePresentation: HomeScreenPresentation {
        guard let snapshot = selectedPetSnapshot else { return .empty }
        let activeCycle = snapshot.activeCycle
        let phase = activeCycle?.phase
        let visualState = homeCareState(snapshot: snapshot)
        let status = homeStatus(snapshot: snapshot)
        let action = homeAction(snapshot: snapshot)
        let stages = homeStages(snapshot: snapshot)
        let canAddTime: Bool
        if let currentStep = activeCycle?.currentStep {
            switch phase {
            case .timing?, .awaitingAction?:
                canAddTime = currentStep.isTimed
            case .ready?, nil:
                canAddTime = false
            }
        } else {
            canAddTime = false
        }

        return HomeScreenPresentation(
            pets: applicationSnapshot?.pets.map {
                HomePetPresentation(
                    id: $0.pet.id,
                    name: $0.pet.name,
                    laundryLabel: $0.pet.responsibility.displayName
                )
            } ?? [],
            selectedPetID: snapshot.pet.id,
            careState: visualState,
            statusTitle: status.title,
            statusDetail: status.detail,
            deadline: activeCycle?.deadline,
            stages: stages,
            primaryAction: action,
            canAddTime: canAddTime,
            canCancelCycle: activeCycle != nil,
            isWorking: isWorking,
            progressMessage: homeProgressMessage,
            announcement: homeAnnouncement,
            historySummary: completedLoadSummary(snapshot.history.totalCompleted),
            streakSummary: streakSummary(snapshot.history.currentStreak)
        )
    }

    var petSummaries: [PetSummaryPresentation] {
        applicationSnapshot?.pets.map { snapshot in
            PetSummaryPresentation(
                id: snapshot.pet.id,
                companionName: snapshot.pet.name,
                laundryLabel: snapshot.pet.responsibility.displayName,
                cadenceSummary: cadenceSummary(snapshot.routine.recurrence),
                routineSummary: snapshot.routine.steps.map(\.displayName).joined(separator: " → "),
                careSummary: careSummary(snapshot),
                characterAssetName: homeCareState(snapshot: snapshot).characterAssetName,
                hasActiveCycle: snapshot.activeCycle != nil,
                canDelete: snapshot.activeCycle == nil
            )
        } ?? []
    }

    var historyState: HistoryViewState {
        guard loadState != .loading else { return .loading }
        return .loaded(historyPresentation)
    }

    var historyPresentation: HistoryPresentation {
        let entries = applicationSnapshot?.pets.flatMap(historyEntries(for:)) ?? []
        let completed = entries.filter { $0.outcome == .completed }
        let average: TimeInterval? = completed.isEmpty
            ? nil
            : completed.map(\.elapsedTime).reduce(0, +) / Double(completed.count)
        let longestCurrentStreak = applicationSnapshot?.pets.map(\.history.currentStreak).max() ?? 0
        return HistoryPresentation(
            entries: entries.sorted { $0.endedAt > $1.endedAt },
            completedLoadCount: completed.count,
            currentStreak: longestCurrentStreak,
            averageElapsedTime: average,
            showsPetNames: (applicationSnapshot?.pets.count ?? 0) > 1
        )
    }

    var settingsPresentation: SettingsPresentation {
        SettingsPresentation(
            notificationsEnabled: preferences.notificationsEnabled,
            notificationSoundsEnabled: preferences.notificationSoundsEnabled,
            hapticsEnabled: preferences.hapticsEnabled,
            stageCompletionRemindersEnabled: preferences.stageCompletionRemindersEnabled,
            careDueRemindersEnabled: preferences.careDueRemindersEnabled,
            appearance: settingsAppearance(from: preferences.appearance),
            notificationPermission: settingsPermission(
                applicationSnapshot?.notificationAuthorization.status ?? .notDetermined
            ),
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0",
            buildNumber: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1",
            privacyPolicyURL: externalLinks.privacyPolicyURL,
            supportURL: externalLinks.supportURL
        )
    }

    func historyEntry(id: UUID) -> HistoryEntryPresentation? {
        historyPresentation.entries.first(where: { $0.id == id })
    }
}

private extension AppModel {
    func homeCareState(snapshot: LaundryPetSnapshot) -> HomeCareState {
        if let phase = snapshot.activeCycle?.phase {
            switch phase {
            case .ready:
                return .awaitingAction
            case .timing:
                return .timing
            case .awaitingAction:
                return .awaitingAction
            }
        }
        if let lastCompletedAt = snapshot.pet.lastCompletedAt,
           (applicationSnapshot?.generatedAt ?? Date()).timeIntervalSince(lastCompletedAt) < 15 * 60 {
            return .celebrating
        }
        return snapshot.careState == .readyForCare ? .due : .settled
    }

    func homeStatus(snapshot: LaundryPetSnapshot) -> (title: String, detail: String) {
        guard let cycle = snapshot.activeCycle, let phase = cycle.phase else {
            if let lastCompletedAt = snapshot.pet.lastCompletedAt,
               (applicationSnapshot?.generatedAt ?? Date()).timeIntervalSince(lastCompletedAt) < 15 * 60 {
                return (
                    String(localized: "Back in rhythm"),
                    String(localized: "A full routine is finished. \(snapshot.pet.name) is looking bright.")
                )
            }
            if snapshot.careState == .readyForCare {
                return (
                    String(localized: "Ready for a fresh start"),
                    String(localized: "\(snapshot.pet.name)’s laundry is ready for a wash.")
                )
            }
            if let dueDate = snapshot.nextDueDate {
                return (
                    String(localized: "All settled in"),
                    String(localized: "Next care \(dueDate.formatted(.relative(presentation: .named))).")
                )
            }
            return (
                String(localized: "Ready when you are"),
                String(localized: "Start a load whenever this laundry needs care.")
            )
        }

        let step = cycle.routineSnapshot.steps[phase.stepIndex]
        switch phase {
        case .ready:
            return (
                String(localized: "Ready to \(step.displayName.lowercased())"),
                step.isTimed
                    ? String(localized: "Start the timer when the laundry is in place.")
                    : String(localized: "Confirm this step when the laundry is finished.")
            )
        case .timing:
            return (
                String(localized: "\(step.displayName) in progress"),
                String(localized: "The timer is based on its saved finish time.")
            )
        case .awaitingAction:
            let nextIndex = phase.stepIndex + 1
            if cycle.routineSnapshot.steps.indices.contains(nextIndex) {
                return (
                    String(localized: "\(step.displayName) is ready"),
                    String(localized: "Move the laundry to \(cycle.routineSnapshot.steps[nextIndex].displayName.lowercased()).")
                )
            }
            return (
                String(localized: "One last step"),
                String(localized: "Confirm the laundry is finished and bring your companion home.")
            )
        }
    }

    func homeAction(snapshot: LaundryPetSnapshot) -> HomeActionPresentation? {
        guard let cycle = snapshot.activeCycle, let phase = cycle.phase else {
            let firstStep = snapshot.routine.steps.first?.displayName.lowercased()
                ?? String(localized: "laundry")
            return HomeActionPresentation(
                kind: .startCycle,
                title: String(localized: "Start \(firstStep)"),
                symbolName: snapshot.routine.steps.first.map(symbolName(for:)) ?? "play.fill",
                isEnabled: !isWorking
            )
        }

        let step = cycle.routineSnapshot.steps[phase.stepIndex]
        switch phase {
        case .timing:
            return nil
        case .ready:
            let title = step.isTimed
                ? String(localized: "Start \(step.displayName.lowercased())")
                : String(localized: "Mark \(step.displayName.lowercased()) done")
            return HomeActionPresentation(
                kind: .advanceCycle,
                title: title,
                symbolName: step.isTimed ? "play.fill" : "checkmark",
                isEnabled: !isWorking
            )
        case .awaitingAction:
            let nextIndex = phase.stepIndex + 1
            if cycle.routineSnapshot.steps.indices.contains(nextIndex) {
                let next = cycle.routineSnapshot.steps[nextIndex]
                return HomeActionPresentation(
                    kind: .advanceCycle,
                    title: String(localized: "Move to \(next.displayName.lowercased())"),
                    symbolName: "arrow.right",
                    isEnabled: !isWorking
                )
            }
            return HomeActionPresentation(
                kind: .completeCycle,
                title: String(localized: "Finish this cycle"),
                symbolName: "checkmark",
                isEnabled: !isWorking
            )
        }
    }

    func homeStages(snapshot: LaundryPetSnapshot) -> [HomeStagePresentation] {
        let steps = snapshot.activeCycle?.routineSnapshot.steps ?? snapshot.routine.steps
        let currentIndex = snapshot.activeCycle?.phase?.stepIndex
        return steps.enumerated().map { index, step in
            let status: HomeStageStatus
            if let currentIndex {
                status = index < currentIndex ? .completed : (index == currentIndex ? .current : .upcoming)
            } else {
                status = index == 0 ? .current : .upcoming
            }
            return HomeStagePresentation(
                id: step.id,
                title: step.displayName,
                symbolName: symbolName(for: step),
                detail: step.duration.map(shortDuration),
                status: status
            )
        }
    }

    func historyEntries(for snapshot: LaundryPetSnapshot) -> [HistoryEntryPresentation] {
        snapshot.cycles.compactMap { cycle in
            guard cycle.status != .active,
                  let endedAt = cycle.completedAt ?? cycle.cancelledAt else {
                return nil
            }
            let events = snapshot.events.filter { $0.cycleID == cycle.id }
            let steps = cycle.routineSnapshot.steps.enumerated().map { index, step in
                let startEventKind: LaundryDomain.CycleEventKind = step.isTimed
                    ? .stepStarted
                    : .stepReady
                let started = events.first(where: {
                    $0.stepIndex == index && $0.kind == startEventKind
                })?.occurredAt
                let ended = events.first(where: {
                    $0.stepIndex == index && $0.kind == .stepCompleted
                })?.occurredAt
                return HistoryStepPresentation(
                    id: step.id,
                    name: step.displayName,
                    startedAt: started,
                    endedAt: ended,
                    plannedDuration: step.duration
                )
            }
            return HistoryEntryPresentation(
                id: cycle.id,
                petID: snapshot.pet.id,
                companionName: snapshot.pet.name,
                laundryLabel: snapshot.pet.responsibility.displayName,
                routineName: cycle.routineSnapshot.name,
                startedAt: cycle.startedAt,
                endedAt: endedAt,
                outcome: cycle.status == .completed ? .completed : .cancelled,
                steps: steps
            )
        }
    }

    func careSummary(_ snapshot: LaundryPetSnapshot) -> String {
        if let cycle = snapshot.activeCycle, let step = cycle.currentStep {
            return String(localized: "\(step.displayName) in progress")
        }
        if snapshot.careState == .readyForCare { return String(localized: "Ready for care") }
        return String(localized: "All settled in")
    }

    func completedLoadSummary(_ count: Int) -> String? {
        switch count {
        case 0:
            String(localized: "Your first finished load will appear here")
        case 1:
            String(localized: "1 load completed")
        default:
            String(localized: "\(count) loads completed")
        }
    }

    func streakSummary(_ count: Int) -> String? {
        switch count {
        case 0:
            String(localized: "Every finished load starts a rhythm")
        case 1:
            String(localized: "1 load in rhythm")
        default:
            String(localized: "\(count) loads in rhythm")
        }
    }

    func symbolName(for step: LaundryDomain.RoutineStep) -> String {
        switch step.kind {
        case .wash:
            "washer"
        case .dry:
            "dryer"
        case .hangDry:
            "wind"
        case .putAway:
            "cabinet"
        case .custom:
            "checklist"
        }
    }

    func shortDuration(_ duration: TimeInterval) -> String {
        Duration.seconds(Int(duration)).formatted(
            .units(allowed: [.hours, .minutes], width: .abbreviated, maximumUnitCount: 1)
        )
    }

    func settingsPermission(
        _ status: NotificationAuthorizationStatus
    ) -> NotificationPermissionPresentation {
        switch status {
        case .notDetermined:
            .notDetermined
        case .denied:
            .denied
        case .authorized:
            .authorized
        case .provisional:
            .provisional
        case .ephemeral:
            .ephemeral
        case .unavailable:
            .unavailable
        }
    }

    func settingsAppearance(from appearance: AppAppearancePreference) -> SettingsAppearance {
        switch appearance {
        case .system:
            .system
        case .light:
            .light
        case .dark:
            .dark
        }
    }
}
