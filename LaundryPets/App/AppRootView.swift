import SwiftUI

struct AppRootView: View {
    @Bindable var model: AppModel

    @Environment(\.openURL) private var openURL

    var body: some View {
        Group {
            switch model.loadState {
            case .loading:
                LoadingStateView()
            case let .failed(message):
                if model.canResetSettingsForRecovery {
                    RecoveryStateView(
                        title: "Laundry Pets couldn’t open",
                        verbatimMessage: message,
                        retry: model.retryBootstrap,
                        secondaryActionTitle: "Reset Saved Settings",
                        secondaryAction: model.resetSettingsForRecovery
                    )
                } else {
                    RecoveryStateView(
                        title: "Laundry Pets couldn’t open",
                        verbatimMessage: message,
                        retry: model.retryBootstrap
                    )
                }
            case .ready:
                appTabs
            }
        }
        .preferredColorScheme(model.preferredColorScheme)
        .tint(LaundryTheme.accent)
        .fullScreenCover(isPresented: onboardingBinding) {
            onboardingFlow
        }
        .sheet(item: $model.presentedSheet) { sheet in
            sheetContent(sheet)
        }
        .alert("Something needs another moment", isPresented: errorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "Please try again.")
        }
    }

    private var appTabs: some View {
        TabView(selection: $model.selectedTab) {
            Tab("Home", systemImage: "house", value: AppTab.home) {
                NavigationStack {
                    HomeView(
                        presentation: model.homePresentation,
                        onSelectPet: { model.selectedPetID = $0 },
                        onAddPet: { model.presentedSheet = .addPet },
                        onOpenPet: { model.presentedSheet = .editPet($0) },
                        onPrimaryAction: model.performHomePrimaryAction,
                        onAddTime: model.addTenMinutes,
                        onCancelCycle: model.cancelSelectedCycle,
                        onShowHistory: { model.selectedTab = .history },
                        onRefresh: model.refresh
                    )
                }
            }

            Tab("History", systemImage: "clock.arrow.circlepath", value: AppTab.history) {
                NavigationStack {
                    HistoryView(
                        state: model.historyState,
                        onRetry: { Task { await model.refresh() } },
                        onSelectEntry: { model.presentedSheet = .historyDetail($0) }
                    )
                }
            }

            Tab("Settings", systemImage: "gearshape", value: AppTab.settings) {
                NavigationStack {
                    SettingsView(
                        settings: model.settingsPresentation,
                        onChange: model.applySettingsChange,
                        onOpenSystemSettings: openSystemSettings,
                        onResetPreferences: model.resetPreferences,
                        onDeleteAllData: model.deleteAllData
                    )
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Companions", systemImage: "person.2") {
                                model.presentedSheet = .managePets
                            }
                        }
                    }
                }
            }
        }
    }

    private var onboardingFlow: some View {
        OnboardingFlowView(
            initialPermission: onboardingPermission,
            onSetUpLater: model.setUpLater,
            onRequestNotifications: model.requestNotificationsForOnboarding,
            onOpenSystemSettings: openSystemSettings,
            onComplete: model.completeOnboarding
        )
    }

    @ViewBuilder
    private func sheetContent(_ sheet: AppSheet) -> some View {
        switch sheet {
        case .addPet:
            NavigationStack {
                PetEditorView(
                    mode: .add,
                    initialDraft: PetEditorDraft(),
                    onCancel: dismissSheet,
                    onSave: { draft in
                        try await model.createPet(from: draft)
                        dismissSheet()
                    }
                )
            }
            .tint(LaundryTheme.accent)
        case let .editPet(id):
            NavigationStack {
                if let draft = model.petEditorDraft(id: id) {
                    PetEditorView(
                        mode: .edit(petID: id),
                        initialDraft: draft,
                        onCancel: dismissSheet,
                        onSave: { updatedDraft in
                            try await model.updatePet(id: id, from: updatedDraft)
                            dismissSheet()
                        },
                        onDelete: deleteAction(for: id)
                    )
                } else {
                    RecoveryStateView(
                        title: "Companion unavailable",
                        message: "This companion may have been removed on another screen.",
                        retry: dismissSheet
                    )
                }
            }
            .tint(LaundryTheme.accent)
        case .managePets:
            NavigationStack {
                PetManagementView(
                    pets: model.petSummaries,
                    onAdd: { model.presentedSheet = .addPet },
                    onEdit: { model.presentedSheet = .editPet($0) },
                    onDelete: model.deletePet
                )
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done", action: dismissSheet)
                    }
                }
            }
            .tint(LaundryTheme.accent)
        case let .historyDetail(id):
            NavigationStack {
                if let entry = model.historyEntry(id: id) {
                    HistoryDetailView(entry: entry)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done", action: dismissSheet)
                            }
                        }
                } else {
                    RecoveryStateView(
                        title: "History entry unavailable",
                        message: "Refresh history and try again.",
                        retry: dismissSheet
                    )
                }
            }
            .tint(LaundryTheme.accent)
        }
    }

    private var onboardingBinding: Binding<Bool> {
        Binding(
            get: { model.shouldPresentOnboarding },
            set: { isPresented in
                if !isPresented, model.shouldPresentOnboarding {
                    model.setUpLater()
                }
            }
        )
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    model.errorMessage = nil
                }
            }
        )
    }

    private var onboardingPermission: OnboardingNotificationPermission {
        switch model.applicationSnapshot?.notificationAuthorization.status ?? .notDetermined {
        case .notDetermined:
            .notDetermined
        case .denied:
            .denied
        case .unavailable:
            .unavailable
        case .authorized:
            .authorized
        case .ephemeral:
            .ephemeral
        case .provisional:
            .provisional
        }
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        openURL(url)
    }

    private func dismissSheet() {
        model.presentedSheet = nil
    }

    private func deleteAction(
        for id: UUID
    ) -> (@MainActor @Sendable () async throws -> Void)? {
        guard model.petSummaries.first(where: { $0.id == id })?.canDelete == true else {
            return nil
        }
        return { [model] in
            try await model.deletePet(id: id)
            model.presentedSheet = nil
        }
    }
}
