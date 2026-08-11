import SwiftUI

struct SettingsView: View {
    let settings: SettingsPresentation
    let onChange: @MainActor (SettingsChange) async throws -> Void
    let onOpenSystemSettings: () -> Void
    let onResetPreferences: @MainActor () async throws -> Void
    let onDeleteAllData: @MainActor () async throws -> Void

    @State private var pendingControls: Set<SettingsControl> = []
    @State private var pendingChanges: [SettingsControl: SettingsChange] = [:]
    @State private var showsResetConfirmation: Bool = false
    @State private var showsDeleteConfirmation: Bool = false
    @State private var errorTitle: String?
    @State private var errorMessage: String?

    var body: some View {
        Form {
            notificationSection
            feedbackSection
            appearanceSection
            informationSection
            dataSection
        }
        .navigationTitle("Settings")
        .confirmationDialog(
            "Reset settings?",
            isPresented: $showsResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("Reset Settings", role: .destructive) {
                perform(.reset, operation: onResetPreferences)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Notification, sound, haptic, reminder, and appearance preferences will return to their defaults. Your companions and history will stay.")
        }
        .alert("Delete all laundry data?", isPresented: $showsDeleteConfirmation) {
            Button("Delete Everything", role: .destructive) {
                perform(.deleteAllData, operation: onDeleteAllData)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Every companion, active routine, and history entry will be removed from this iPhone. This can’t be undone.")
        }
        .alert(
            errorTitle ?? String(localized: "Setting wasn’t changed"),
            isPresented: errorAlertBinding
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? String(localized: "Please try again."))
        }
        .onChange(of: settings) { _, updatedSettings in
            reconcilePendingChanges(with: updatedSettings)
        }
    }
}

private extension SettingsView {
    private var notificationSection: some View {
        Section {
            switch settings.notificationPermission {
            case .notDetermined:
                Button("Turn On Notifications", systemImage: "bell.badge") {
                    apply(.notificationsEnabled(true))
                }
                .disabled(hasPendingOperation)
                .accessibilityIdentifier("settings.notifications.enable")
            case .denied:
                notificationPermissionStatus
                Button("Open iPhone Settings", systemImage: "arrow.up.forward.app", action: onOpenSystemSettings)
            case .unavailable:
                notificationPermissionStatus
            case .authorized, .provisional, .ephemeral:
                settingsToggle(
                    "Notifications",
                    systemImage: "bell",
                    control: .notifications,
                    fallback: settings.notificationsEnabled,
                    change: SettingsChange.notificationsEnabled
                )
            }

            settingsToggle(
                "Timer-ready reminders",
                systemImage: "timer",
                control: .stageCompletionReminders,
                fallback: settings.stageCompletionRemindersEnabled,
                change: SettingsChange.stageCompletionRemindersEnabled
            )
            .disabled(!notificationsAvailable || hasPendingOperation)

            settingsToggle(
                "Laundry-due reminders",
                systemImage: "calendar.badge.clock",
                control: .careDueReminders,
                fallback: settings.careDueRemindersEnabled,
                change: SettingsChange.careDueRemindersEnabled
            )
            .disabled(!notificationsAvailable || hasPendingOperation)

            settingsToggle(
                "Notification sounds",
                systemImage: "speaker.wave.2",
                control: .notificationSounds,
                fallback: settings.notificationSoundsEnabled,
                change: SettingsChange.notificationSoundsEnabled
            )
            .disabled(!notificationsAvailable || hasPendingOperation)
        } header: {
            Text("Notifications")
                .foregroundStyle(LaundryTheme.secondaryInk)
        } footer: {
            Text(notificationFooter)
                .foregroundStyle(LaundryTheme.secondaryInk)
        }
    }

    private var feedbackSection: some View {
        Section {
            settingsToggle(
                "Haptic feedback",
                systemImage: "iphone.radiowaves.left.and.right",
                control: .haptics,
                fallback: settings.hapticsEnabled,
                change: SettingsChange.hapticsEnabled
            )
        } header: {
            Text("Feedback")
                .foregroundStyle(LaundryTheme.secondaryInk)
        } footer: {
            Text("Haptics confirm important actions such as advancing a laundry step. Reduce Motion is always respected independently in iPhone Settings.")
                .foregroundStyle(LaundryTheme.secondaryInk)
        }
    }

    private var appearanceSection: some View {
        Section {
            Picker("Appearance", selection: appearanceBinding) {
                ForEach(SettingsAppearance.allCases) { appearance in
                    Text(appearance.title).tag(appearance)
                }
            }
            .pickerStyle(.navigationLink)
            .foregroundStyle(LaundryTheme.ink)
            .disabled(hasPendingOperation)
        } header: {
            Text("Appearance")
                .foregroundStyle(LaundryTheme.secondaryInk)
        }
    }

    private var informationSection: some View {
        Section {
            NavigationLink {
                LaundryPetsPrivacyView(
                    privacyPolicyURL: settings.privacyPolicyURL
                )
            } label: {
                Label("Privacy", systemImage: "hand.raised")
            }

            if let supportURL = settings.supportURL {
                Link(destination: supportURL) {
                    Label("Help & Support", systemImage: "arrow.up.right.square")
                }
                .accessibilityHint("Opens in your browser")
                .accessibilityIdentifier("settings.supportLink")
            }

            NavigationLink {
                LaundryPetsAboutView(
                    appVersion: settings.appVersion,
                    buildNumber: settings.buildNumber
                )
            } label: {
                Label("About Laundry Pets", systemImage: "info.circle")
            }
        }
    }

    private var dataSection: some View {
        Section {
            Button("Reset Settings", systemImage: "arrow.counterclockwise") {
                showsResetConfirmation = true
            }
            .disabled(hasPendingOperation)
            .accessibilityIdentifier("settings.reset")

            Button("Delete All Laundry Data", systemImage: "trash", role: .destructive) {
                showsDeleteConfirmation = true
            }
            .foregroundStyle(LaundryTheme.destructive)
            .disabled(hasPendingOperation)
            .accessibilityIdentifier("settings.deleteAllData")
        } header: {
            Text("Data")
                .foregroundStyle(LaundryTheme.secondaryInk)
        } footer: {
            Text("Laundry Pets stores its first-release data locally on this iPhone.")
                .foregroundStyle(LaundryTheme.secondaryInk)
        }
    }

    private var notificationPermissionStatus: some View {
        LabeledContent {
            Text(settings.notificationPermission.statusText)
                .foregroundStyle(LaundryTheme.secondaryInk)
        } label: {
            Text("Notifications")
        }
    }

    private var notificationsAvailable: Bool {
        settings.notificationPermission.canSchedule
            && displayedBool(for: .notifications, fallback: settings.notificationsEnabled)
            && !hasPendingOperation
    }

    private var notificationFooter: String {
        switch settings.notificationPermission {
        case .notDetermined:
            String(localized: "Laundry Pets asks only after showing how timers and due reminders help. You can continue without notifications.")
        case .denied:
            String(localized: "Notification permission is off at the system level. Open iPhone Settings to allow it again.")
        case .unavailable:
            String(localized: "Notifications aren’t available in the current environment. Timers still reconcile when you return to Laundry Pets.")
        case .authorized, .provisional, .ephemeral:
            String(localized: "Timer-ready reminders identify the companion and next physical action. Laundry-due reminders follow each companion’s care rhythm.")
        }
    }

    private var appearanceBinding: Binding<SettingsAppearance> {
        Binding(
            get: {
                if case let .appearance(pendingAppearance) = pendingChanges[.appearance] {
                    return pendingAppearance
                }
                return settings.appearance
            },
            set: { apply(.appearance($0)) }
        )
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { errorTitle != nil || errorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    errorTitle = nil
                    errorMessage = nil
                }
            }
        )
    }

    private func settingsToggle(
        _ title: LocalizedStringKey,
        systemImage: String,
        control: SettingsControl,
        fallback: Bool,
        change: @escaping (Bool) -> SettingsChange
    ) -> some View {
        Toggle(isOn: Binding(
            get: { displayedBool(for: control, fallback: fallback) },
            set: { apply(change($0)) }
        )) {
            Label(title, systemImage: systemImage)
        }
        .disabled(hasPendingOperation)
    }

    private var hasPendingOperation: Bool {
        !pendingControls.isEmpty
    }

    private func displayedBool(for control: SettingsControl, fallback: Bool) -> Bool {
        guard let pendingChange: SettingsChange = pendingChanges[control] else {
            return fallback
        }

        switch pendingChange {
        case let .notificationsEnabled(value),
             let .notificationSoundsEnabled(value),
             let .hapticsEnabled(value),
             let .stageCompletionRemindersEnabled(value),
             let .careDueRemindersEnabled(value):
            return value
        case .appearance:
            return fallback
        }
    }

    private func apply(_ change: SettingsChange) {
        let control: SettingsControl = change.control
        guard !hasPendingOperation else { return }
        pendingControls.insert(control)
        pendingChanges[control] = change

        Task { @MainActor in
            do {
                try await onChange(change)
            } catch {
                errorTitle = String(localized: "Setting wasn’t changed")
                errorMessage = error.localizedDescription
                pendingChanges.removeValue(forKey: control)
            }
            pendingControls.remove(control)
        }
    }

    private func perform(
        _ control: SettingsControl,
        operation: @escaping @MainActor () async throws -> Void
    ) {
        guard pendingControls.isEmpty else { return }
        pendingControls.insert(control)

        Task { @MainActor in
            do {
                try await operation()
                if control == .reset {
                    pendingChanges.removeAll()
                }
            } catch {
                switch control {
                case .deleteAllData:
                    errorTitle = String(localized: "Laundry data wasn’t deleted")
                case .reset:
                    errorTitle = String(localized: "Settings weren’t reset")
                default:
                    errorTitle = String(localized: "Setting wasn’t changed")
                }
                errorMessage = error.localizedDescription
            }
            pendingControls.remove(control)
        }
    }

    private func reconcilePendingChanges(with updatedSettings: SettingsPresentation) {
        let reflectedControls: [SettingsControl] = pendingChanges.compactMap { control, change in
            updatedSettings.reflects(change) ? control : nil
        }
        for control in reflectedControls {
            pendingChanges.removeValue(forKey: control)
        }
    }
}

private extension SettingsPresentation {
    func reflects(_ change: SettingsChange) -> Bool {
        switch change {
        case let .notificationsEnabled(value):
            notificationsEnabled == value
                || (value && !notificationPermission.canSchedule)
        case let .notificationSoundsEnabled(value):
            notificationSoundsEnabled == value
        case let .hapticsEnabled(value):
            hapticsEnabled == value
        case let .stageCompletionRemindersEnabled(value):
            stageCompletionRemindersEnabled == value
        case let .careDueRemindersEnabled(value):
            careDueRemindersEnabled == value
        case let .appearance(value):
            appearance == value
        }
    }
}

private struct LaundryPetsPrivacyView: View {
    let privacyPolicyURL: URL?

    var body: some View {
        Form {
            Section {
                Text("Laundry Pets stores companion, routine, timer, preference, and history data locally on this iPhone.")
                Text("The first release has no account, advertising, analytics, or required network connection.")
            } header: {
                Text("Your data")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }

            Section {
                privacyValue("Account", value: "Not required")
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(String(localized: "Account"))
                    .accessibilityValue(String(localized: "Not required"))
                    .accessibilityIdentifier("privacy.account")
                privacyValue("Analytics", value: "None")
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(String(localized: "Analytics"))
                    .accessibilityValue(String(localized: "None"))
                    .accessibilityIdentifier("privacy.analytics")
                privacyValue("Advertising", value: "None")
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(String(localized: "Advertising"))
                    .accessibilityValue(String(localized: "None"))
                    .accessibilityIdentifier("privacy.advertising")
                privacyValue("Cloud sync", value: "Not included")
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(String(localized: "Cloud sync"))
                    .accessibilityValue(String(localized: "Not included"))
                    .accessibilityIdentifier("privacy.cloudSync")
            } header: {
                Text("At a glance")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }

            Section {
                Text("When notifications are enabled, iOS receives only the local reminder content needed to identify the relevant companion and laundry step. Laundry Pets does not send that information to a server.")
            } header: {
                Text("Notifications")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }

            if let privacyPolicyURL {
                Section {
                    Link(destination: privacyPolicyURL) {
                        Label(
                            "View full privacy policy",
                            systemImage: "arrow.up.right.square"
                        )
                    }
                    .accessibilityHint("Opens in your browser")
                    .accessibilityIdentifier("privacy.policyLink")
                }
            }
        }
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func privacyValue(
        _ title: LocalizedStringKey,
        value: LocalizedStringKey
    ) -> some View {
        LabeledContent {
            Text(value)
                .foregroundStyle(LaundryTheme.secondaryInk)
        } label: {
            Text(title)
        }
    }
}

private struct LaundryPetsAboutView: View {
    let appVersion: String
    let buildNumber: String

    var body: some View {
        Form {
            Section {
                VStack(spacing: 14) {
                    Image("TumbleSettled")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 124)
                        .accessibilityHidden(true)

                    Text("Laundry Pets")
                        .font(.title2.weight(.bold))
                    Text("A gentle companion for getting laundry all the way done.")
                        .foregroundStyle(LaundryTheme.secondaryInk)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }

            Section {
                LabeledContent {
                    Text(appVersion)
                        .foregroundStyle(LaundryTheme.secondaryInk)
                } label: {
                    Text("App version")
                }
                LabeledContent {
                    Text(buildNumber)
                        .foregroundStyle(LaundryTheme.secondaryInk)
                } label: {
                    Text("Build")
                }
            } header: {
                Text("Version")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}
