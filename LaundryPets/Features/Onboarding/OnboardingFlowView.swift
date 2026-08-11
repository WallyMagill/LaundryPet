import SwiftUI
import UIKit

struct OnboardingFlowView: View {
    let showsWelcome: Bool
    let onSetUpLater: (() -> Void)?
    let onRequestNotifications: @MainActor () async throws -> OnboardingNotificationPermission
    let onOpenSystemSettings: () -> Void
    let onComplete: @MainActor (OnboardingDraft) async throws -> Void

    @State private var draft: OnboardingDraft
    @State private var permission: OnboardingNotificationPermission
    @State private var step: Step
    @State private var isWorking: Bool = false
    @State private var showsCustomRoutineEditor: Bool = false
    @State private var errorMessage: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion: Bool

    init(
        initialDraft: OnboardingDraft = OnboardingDraft(),
        initialPermission: OnboardingNotificationPermission = .notDetermined,
        showsWelcome: Bool = true,
        onSetUpLater: (() -> Void)? = nil,
        onRequestNotifications: @escaping @MainActor () async throws -> OnboardingNotificationPermission,
        onOpenSystemSettings: @escaping () -> Void,
        onComplete: @escaping @MainActor (OnboardingDraft) async throws -> Void
    ) {
        self.showsWelcome = showsWelcome
        _draft = State(initialValue: initialDraft)
        _permission = State(initialValue: initialPermission)
        _step = State(initialValue: showsWelcome ? .welcome : .identity)
        self.onSetUpLater = onSetUpLater
        self.onRequestNotifications = onRequestNotifications
        self.onOpenSystemSettings = onOpenSystemSettings
        self.onComplete = onComplete
    }

    var body: some View {
        NavigationStack {
            Group {
                switch step {
                case .welcome:
                    WelcomeStepView(onContinue: { advance(to: .identity) })
                case .identity:
                    setupForm {
                        PetIdentitySections(draft: $draft.pet)
                    }
                case .cadence:
                    setupForm {
                        PetCadenceSection(cadence: $draft.pet.cadence)
                    }
                case .routine:
                    RoutinePickerView(
                        selectedTemplate: draft.pet.routineTemplate,
                        customRoutine: draft.pet.routine,
                        onSelectTemplate: selectTemplate,
                        onEditCustom: { showsCustomRoutineEditor = true }
                    )
                case .notifications:
                    notificationStep
                }
            }
            .navigationTitle(step.navigationTitle)
            .navigationBarTitleDisplayMode(step == .welcome ? .large : .inline)
            .toolbar { toolbarContent }
            .safeAreaInset(edge: .bottom) {
                if step != .welcome {
                    bottomAction
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.24), value: step)
        }
        .tint(LaundryTheme.accent)
        .sheet(isPresented: $showsCustomRoutineEditor) {
            NavigationStack {
                RoutineEditorView(
                    initialDraft: draft.pet.routine,
                    onCancel: { showsCustomRoutineEditor = false },
                    onSave: { updatedRoutine in
                        draft.pet.routineTemplate = .custom
                        draft.pet.routine = updatedRoutine
                        showsCustomRoutineEditor = false
                    }
                )
            }
            .tint(LaundryTheme.accent)
        }
        .alert("Setup needs another moment", isPresented: errorAlertBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? String(localized: "Please try again."))
        }
        .interactiveDismissDisabled(isWorking)
        .onChange(of: step) { _, _ in
            postScreenChange()
        }
    }
}

private extension OnboardingFlowView {
    @ViewBuilder
    func setupForm<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        Form {
            progressSection
            content()
        }
    }

    var notificationStep: some View {
        Form {
            progressSection

            Section {
                VStack(alignment: .leading, spacing: 16) {
                    Image(systemName: "bell.and.waves.left.and.right")
                        .font(.largeTitle)
                        .foregroundStyle(LaundryTheme.ink)
                        .accessibilityHidden(true)

                    Text("Know when the next step is ready")
                        .font(.title2.weight(.bold))

                    Text("Laundry Pets can tell you which companion needs attention when a washer or dryer timer finishes. Due reminders can also help you return to a routine at the rhythm you chose.")
                        .foregroundStyle(LaundryTheme.secondaryInk)
                }
                .padding(.vertical, 8)
                .accessibilityElement(children: .combine)

                permissionControl
            } footer: {
                Text("Notifications stay on this iPhone. You can change stage and due reminders separately in Settings.")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }
        }
    }

    @ViewBuilder
    var permissionControl: some View {
        switch permission {
        case .notDetermined:
            Button("Allow Notifications", systemImage: "bell.badge") {
                requestNotifications()
            }
            .accessibilityIdentifier("onboarding.notifications.allow")
            .disabled(isWorking)
        case .denied:
            VStack(alignment: .leading, spacing: 10) {
                Label("Notifications are off in iPhone Settings", systemImage: "bell.slash")
                    .foregroundStyle(LaundryTheme.secondaryInk)
                Button("Open iPhone Settings", systemImage: "arrow.up.forward.app", action: onOpenSystemSettings)
            }
        case .authorized:
            Label("Notifications are ready", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.primary)
                .accessibilityLabel(String(localized: "Notifications are ready"))
        case .provisional:
            Label("Quiet notifications are ready", systemImage: "checkmark.circle")
                .foregroundStyle(LaundryTheme.secondaryInk)
        case .ephemeral:
            Label("Notifications are ready for this session", systemImage: "checkmark.circle")
                .foregroundStyle(LaundryTheme.secondaryInk)
        case .unavailable:
            Label("Notifications aren’t available on this device", systemImage: "bell.slash")
                .foregroundStyle(LaundryTheme.secondaryInk)
        }
    }

    var progressSection: some View {
        Section {
            ProgressView(value: Double(step.setupPosition), total: Double(Step.setupCount)) {
                Text("Setup progress")
                    .font(.caption)
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }
            .tint(LaundryTheme.accent)
            .accessibilityValue(
                String(localized: "Step \(step.setupPosition) of \(Step.setupCount)")
            )
        }
        .listRowBackground(Color.clear)
    }

    var bottomAction: some View {
        VStack(spacing: 0) {
            Divider()
            Button {
                continueFromCurrentStep()
            } label: {
                HStack(spacing: 10) {
                    if isWorking {
                        ProgressView()
                            .tint(LaundryTheme.actionInk)
                    }
                    Text(bottomActionTitle)
                    if !isWorking {
                        Image(systemName: step == .notifications ? "checkmark" : "arrow.right")
                            .accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(PrimaryActionButtonStyle())
            .disabled(!canContinue || isWorking)
            .accessibilityIdentifier("onboarding.primaryAction")
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.bar)
        }
    }

    @ToolbarContentBuilder
    var toolbarContent: some ToolbarContent {
        if step == .welcome {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Skip Intro") {
                    advance(to: .identity)
                }
                .tint(LaundryTheme.accent)
                .accessibilityIdentifier("onboarding.skipIntro")
            }
        } else {
            if step != .identity || showsWelcome {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Back", systemImage: "chevron.backward") {
                        moveBack()
                    }
                    .tint(LaundryTheme.accent)
                    .disabled(isWorking)
                }
            }

            if step == .identity, let onSetUpLater {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Set Up Later", action: onSetUpLater)
                        .tint(LaundryTheme.accent)
                        .disabled(isWorking)
                }
            }
        }
    }

    var canContinue: Bool {
        switch step {
        case .welcome:
            true
        case .identity:
            !draft.pet.companionName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !draft.pet.laundryLabel.isEmpty
        case .cadence:
            draft.pet.cadence.isValid
        case .routine:
            draft.pet.routine.isValid
        case .notifications:
            draft.pet.isValid
        }
    }

    var bottomActionTitle: String {
        step == .notifications
            ? String(localized: "Finish Setup")
            : String(localized: "Continue")
    }

    var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    errorMessage = nil
                }
            }
        )
    }

    func selectTemplate(_ template: RoutineTemplate) {
        let wasCustom: Bool = draft.pet.routineTemplate == .custom
        draft.pet.routineTemplate = template
        if template == .custom {
            if !wasCustom {
                draft.pet.routine = template.makeDraft()
            }
            showsCustomRoutineEditor = true
        } else {
            draft.pet.routine = template.makeDraft()
        }
    }

    func continueFromCurrentStep() {
        switch step {
        case .welcome:
            advance(to: .identity)
        case .identity:
            advance(to: .cadence)
        case .cadence:
            advance(to: .routine)
        case .routine:
            advance(to: .notifications)
        case .notifications:
            completeSetup()
        }
    }

    func moveBack() {
        switch step {
        case .welcome:
            break
        case .identity:
            if showsWelcome {
                advance(to: .welcome)
            }
        case .cadence:
            advance(to: .identity)
        case .routine:
            advance(to: .cadence)
        case .notifications:
            advance(to: .routine)
        }
    }

    func advance(to nextStep: Step) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.24)) {
            step = nextStep
        }
    }

    func requestNotifications() {
        guard !isWorking else { return }
        isWorking = true

        Task { @MainActor in
            do {
                permission = try await onRequestNotifications()
                draft.wantsNotifications = permission.canSchedule
                UIAccessibility.post(
                    notification: .announcement,
                    argument: permissionAnnouncement
                )
            } catch {
                errorMessage = error.localizedDescription
            }
            isWorking = false
        }
    }

    func completeSetup() {
        guard draft.pet.isValid, !isWorking else { return }
        isWorking = true
        draft.wantsNotifications = permission.canSchedule
        let normalizedDraft: OnboardingDraft = OnboardingDraft(
            pet: draft.pet.normalized(),
            wantsNotifications: draft.wantsNotifications
        )

        Task { @MainActor in
            do {
                try await onComplete(normalizedDraft)
            } catch {
                errorMessage = error.localizedDescription
            }
            isWorking = false
        }
    }

    var permissionAnnouncement: String {
        switch permission {
        case .notDetermined:
            String(localized: "Notification permission has not been requested.")
        case .denied:
            String(localized: "Notifications are off in iPhone Settings.")
        case .authorized:
            String(localized: "Notifications are ready.")
        case .provisional:
            String(localized: "Quiet notifications are ready.")
        case .ephemeral:
            String(localized: "Notifications are ready for this session.")
        case .unavailable:
            String(localized: "Notifications aren’t available on this device.")
        }
    }

    func postScreenChange() {
        Task { @MainActor in
            await Task.yield()
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
    }
}

private extension OnboardingFlowView {
    enum Step: Int, Equatable {
        case welcome
        case identity
        case cadence
        case routine
        case notifications

        static let setupCount: Int = 4

        var setupPosition: Int {
            switch self {
            case .welcome, .identity:
                1
            case .cadence:
                2
            case .routine:
                3
            case .notifications:
                4
            }
        }

        var navigationTitle: LocalizedStringKey {
            switch self {
            case .welcome:
                "Laundry Pets"
            case .identity:
                "Meet your companion"
            case .cadence:
                "Choose a care rhythm"
            case .routine:
                "Choose a routine"
            case .notifications:
                "Stay on track"
            }
        }
    }
}

private struct WelcomeStepView: View {
    let onContinue: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image("OnboardingCare")
                    .resizable()
                    .aspectRatio(1.02, contentMode: .fill)
                    .clipShape(
                        RoundedRectangle(
                            cornerRadius: LaundryTheme.cornerRadius,
                            style: .continuous
                        )
                    )
                    .accessibilityHidden(true)

                VStack(spacing: 12) {
                    Text("A companion for the laundry you keep up with")
                        .font(.title.weight(.bold))
                        .multilineTextAlignment(.center)

                    Text("Give towels, sheets, everyday clothes, or someone’s laundry a gentle routine—and always know the next step.")
                        .font(.body)
                        .foregroundStyle(LaundryTheme.secondaryInk)
                        .multilineTextAlignment(.center)
                }

                Button("Meet Your Companion", systemImage: "arrow.right", action: onContinue)
                    .buttonStyle(PrimaryActionButtonStyle())
                    .accessibilityIdentifier("onboarding.welcome.continue")
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .background(LaundryTheme.canvas)
    }
}
