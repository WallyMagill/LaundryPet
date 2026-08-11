import SwiftUI
import UIKit

struct RoutineEditorView: View {
    let onCancel: () -> Void
    let onSave: @MainActor (RoutineEditorDraft) async throws -> Void

    @State private var draft: RoutineEditorDraft
    @State private var isAddingStep: Bool = false
    @State private var isSaving: Bool = false
    @State private var errorMessage: String?

    init(
        initialDraft: RoutineEditorDraft,
        onCancel: @escaping () -> Void,
        onSave: @escaping @MainActor (RoutineEditorDraft) async throws -> Void
    ) {
        _draft = State(initialValue: initialDraft)
        self.onCancel = onCancel
        self.onSave = onSave
    }

    var body: some View {
        Form {
            Section {
                TextField("Routine name", text: $draft.name)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
            } header: {
                Text("Routine name")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }

            Section {
                ForEach(draft.steps) { step in
                    NavigationLink {
                        RoutineStepEditorView(step: binding(for: step.id))
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: step.kind.systemImage)
                                .frame(width: 24)
                                .foregroundStyle(LaundryTheme.ink)
                                .accessibilityHidden(true)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(step.displayName)
                                    .foregroundStyle(.primary)
                                Text(step.timingSummary)
                                    .font(.subheadline)
                                    .foregroundStyle(LaundryTheme.secondaryInk)
                            }
                        }
                        .frame(minHeight: LaundryTheme.minimumTouchTarget)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(
                        String(localized: "\(step.displayName), \(step.timingSummary)")
                    )
                }
                .onDelete(perform: deleteSteps)
                .onMove(perform: moveSteps)

                Button("Add Step", systemImage: "plus") {
                    isAddingStep = true
                }
                .disabled(draft.steps.count >= 8)
                .accessibilityIdentifier("routineEditor.addStep")
            } header: {
                Text("Steps")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            } footer: {
                Text("Put the steps in the same order you handle the laundry. Manual steps wait for you without running a timer.")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }

            if !draft.validationIssues.isEmpty {
                Section {
                    ForEach(draft.validationIssues) { issue in
                        Label {
                            Text(issue.message)
                                .foregroundStyle(.primary)
                        } icon: {
                            Image(systemName: "exclamationmark.circle")
                                .foregroundStyle(.red)
                        }
                    }
                } header: {
                    Text("Needs attention")
                        .foregroundStyle(LaundryTheme.secondaryInk)
                }
            }
        }
        .disabled(isSaving)
        .accessibilityHidden(isSaving)
        .navigationTitle("Custom routine")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel", action: onCancel)
                    .disabled(isSaving)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Save") {
                    save()
                }
                .disabled(!draft.isValid || isSaving)
                .accessibilityIdentifier("routineEditor.save")
            }
            ToolbarItem(placement: .secondaryAction) {
                EditButton()
                    .disabled(draft.steps.isEmpty || isSaving)
            }
        }
        .confirmationDialog("Add a step", isPresented: $isAddingStep, titleVisibility: .visible) {
            Button("Wash") { addStep(.wash) }
            Button("Dry") { addStep(.dry) }
            Button("Hang Dry") { addStep(.hangDry) }
            Button("Put Away") { addStep(.putAway) }
            Button("Custom Step") { addStep(.custom) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Choose the physical action that comes next.")
        }
        .alert("Routine wasn’t saved", isPresented: errorAlertBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? String(localized: "Please try again."))
        }
        .interactiveDismissDisabled(isSaving)
        .overlay {
            if isSaving {
                ProgressView("Saving routine…")
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(String(localized: "Saving routine"))
            }
        }
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    errorMessage = nil
                }
            }
        )
    }

    private func binding(for stepID: UUID) -> Binding<RoutineStepDraft> {
        Binding(
            get: {
                draft.steps.first(where: { $0.id == stepID }) ?? .preset(.custom)
            },
            set: { updatedStep in
                guard let index = draft.steps.firstIndex(where: { $0.id == stepID }) else {
                    return
                }
                draft.steps[index] = updatedStep
            }
        )
    }

    private func addStep(_ kind: RoutineStepKindDraft) {
        guard draft.steps.count < 8 else { return }
        draft.steps.append(.preset(kind))
    }

    private func deleteSteps(at offsets: IndexSet) {
        draft.steps.remove(atOffsets: offsets)
    }

    private func moveSteps(from source: IndexSet, to destination: Int) {
        draft.steps.move(fromOffsets: source, toOffset: destination)
    }

    private func save() {
        guard draft.isValid, !isSaving else { return }
        isSaving = true
        UIAccessibility.post(
            notification: .announcement,
            argument: String(localized: "Saving routine")
        )
        errorMessage = nil
        let normalizedDraft: RoutineEditorDraft = draft.normalized()

        Task { @MainActor in
            do {
                try await onSave(normalizedDraft)
            } catch {
                errorMessage = error.localizedDescription
            }
            isSaving = false
        }
    }
}

private struct RoutineStepEditorView: View {
    @Binding var step: RoutineStepDraft

    var body: some View {
        Form {
            Section {
                Picker("Type", selection: kindBinding) {
                    Text("Wash").tag(RoutineStepKindDraft.wash)
                    Text("Dry").tag(RoutineStepKindDraft.dry)
                    Text("Hang dry").tag(RoutineStepKindDraft.hangDry)
                    Text("Put away").tag(RoutineStepKindDraft.putAway)
                    Text("Custom").tag(RoutineStepKindDraft.custom)
                }
                .foregroundStyle(LaundryTheme.ink)

                if step.kind == .custom {
                    TextField("Step name", text: $step.customName)
                        .textInputAutocapitalization(.sentences)
                }
            } header: {
                Text("Step")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }

            Section {
                Toggle("Use a timer", isOn: timedBinding)

                if step.isTimed {
                    Stepper(value: durationBinding, in: 1...1_440, step: durationStep) {
                        LabeledContent {
                            Text(step.timingSummary)
                                .foregroundStyle(LaundryTheme.secondaryInk)
                        } label: {
                            Text("Duration")
                        }
                    }
                    .accessibilityValue(step.timingSummary)
                }
            } footer: {
                Text(timerFooter)
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }
        }
        .navigationTitle(step.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var kindBinding: Binding<RoutineStepKindDraft> {
        Binding(
            get: { step.kind },
            set: { newKind in
                step.kind = newKind
                let defaultDuration: Int? = newKind.defaultDurationMinutes
                step.isTimed = defaultDuration != nil
                step.durationMinutes = defaultDuration
                if newKind != .custom {
                    step.customName = ""
                }
            }
        )
    }

    private var timedBinding: Binding<Bool> {
        Binding(
            get: { step.isTimed },
            set: { isTimed in
                step.isTimed = isTimed
                step.durationMinutes = isTimed ? (step.durationMinutes ?? 30) : nil
            }
        )
    }

    private var durationBinding: Binding<Int> {
        Binding(
            get: { step.durationMinutes ?? 30 },
            set: { step.durationMinutes = $0 }
        )
    }

    private var durationStep: Int {
        (step.durationMinutes ?? 0) >= 60 ? 15 : 5
    }

    private var timerFooter: String {
        step.isTimed
            ? String(localized: "The timer marks when this step is ready. Laundry Pets will still wait for you to confirm the next action.")
            : String(localized: "This step waits until you mark it complete.")
    }
}
