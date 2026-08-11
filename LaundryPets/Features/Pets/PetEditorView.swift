import SwiftUI
import UIKit

struct PetEditorView: View {
    let mode: PetEditorMode
    let onCancel: () -> Void
    let onSave: @MainActor (PetEditorDraft) async throws -> Void
    let onDelete: (@MainActor () async throws -> Void)?

    @State private var draft: PetEditorDraft
    @State private var workingOperation: WorkingOperation?
    @State private var showsDeleteConfirmation: Bool = false
    @State private var errorMessage: String?
    @State private var errorTitle: String = String(localized: "Couldn’t save changes")

    init(
        mode: PetEditorMode,
        initialDraft: PetEditorDraft,
        onCancel: @escaping () -> Void,
        onSave: @escaping @MainActor (PetEditorDraft) async throws -> Void,
        onDelete: (@MainActor () async throws -> Void)? = nil
    ) {
        self.mode = mode
        _draft = State(initialValue: initialDraft)
        self.onCancel = onCancel
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        Form {
            PetIdentitySections(draft: $draft)
            PetCadenceSection(cadence: $draft.cadence)

            Section {
                NavigationLink {
                    PetRoutineSelectionView(draft: $draft)
                } label: {
                    LabeledContent {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(draft.routine.name)
                            Text(draft.routine.stepSummary)
                                .font(.caption)
                                .multilineTextAlignment(.trailing)
                        }
                        .foregroundStyle(LaundryTheme.secondaryInk)
                    } label: {
                        Label("Routine", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                    }
                }
            } header: {
                Text("Laundry routine")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            } footer: {
                Text("The routine sets the steps and default timer lengths for future loads.")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }

            if !draft.validationMessages.isEmpty {
                Section {
                    ForEach(Array(draft.validationMessages.enumerated()), id: \.offset) { _, message in
                        Label {
                            Text(message)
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

            if case .edit = mode {
                Section {
                    if onDelete != nil {
                        Button("Delete Companion", systemImage: "trash", role: .destructive) {
                            showsDeleteConfirmation = true
                        }
                        .foregroundStyle(LaundryTheme.destructive)
                        .disabled(isWorking)
                        .accessibilityIdentifier("petEditor.delete")
                    } else {
                        Label("Finish or end the active routine before deleting this companion.", systemImage: "timer")
                            .foregroundStyle(LaundryTheme.secondaryInk)
                    }
                } footer: {
                    Text("Deleting removes this companion’s routine and history from this iPhone.")
                        .foregroundStyle(LaundryTheme.secondaryInk)
                }
            }
        }
        .disabled(isWorking)
        .accessibilityHidden(isWorking)
        .navigationTitle(mode.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel", action: onCancel)
                    .disabled(isWorking)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Save") {
                    save()
                }
                .disabled(!draft.isValid || isWorking)
                .accessibilityIdentifier("petEditor.save")
            }
        }
        .confirmationDialog(
            deleteConfirmationTitle,
            isPresented: $showsDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete Companion", role: .destructive) {
                deletePet()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Its routine and history will be removed from this iPhone. This can’t be undone.")
        }
        .alert(errorTitle, isPresented: errorAlertBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? String(localized: "Please try again."))
        }
        .interactiveDismissDisabled(isWorking)
        .overlay {
            if isWorking {
                ProgressView(progressMessage)
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(progressMessage)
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

    private var isWorking: Bool { workingOperation != nil }

    private var progressMessage: String {
        switch workingOperation {
        case .saving where mode == .add:
            String(localized: "Creating companion…")
        case .saving:
            String(localized: "Saving changes…")
        case .deleting:
            String(localized: "Deleting companion…")
        case nil:
            ""
        }
    }

    private var deleteConfirmationTitle: String {
        guard !draft.companionName.isEmpty else {
            return String(localized: "Delete this companion?")
        }
        return String(localized: "Delete \(draft.companionName)?")
    }

    private func save() {
        guard draft.isValid, !isWorking else { return }
        workingOperation = .saving
        errorTitle = String(localized: "Couldn’t save changes")
        UIAccessibility.post(notification: .announcement, argument: progressMessage)
        let normalizedDraft: PetEditorDraft = draft.normalized()

        Task { @MainActor in
            do {
                try await onSave(normalizedDraft)
            } catch {
                errorMessage = error.localizedDescription
            }
            workingOperation = nil
        }
    }

    private func deletePet() {
        guard let onDelete, !isWorking else { return }
        workingOperation = .deleting
        errorTitle = String(localized: "Companion wasn’t deleted")
        UIAccessibility.post(notification: .announcement, argument: progressMessage)

        Task { @MainActor in
            do {
                try await onDelete()
            } catch {
                errorMessage = error.localizedDescription
            }
            workingOperation = nil
        }
    }

    private enum WorkingOperation {
        case saving
        case deleting
    }
}

struct PetIdentitySections: View {
    @Binding var draft: PetEditorDraft

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize: DynamicTypeSize

    var body: some View {
        Section {
            TextField("Companion name", text: $draft.companionName)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .accessibilityHint(
                    String(localized: "Required. Enter a name to continue.")
                )
        } header: {
            Text("Companion")
                .foregroundStyle(LaundryTheme.secondaryInk)
        } footer: {
            Text("Choose a short name you’ll enjoy seeing in reminders.")
                .foregroundStyle(LaundryTheme.secondaryInk)
        }

        Section {
            if dynamicTypeSize.isAccessibilitySize {
                responsibilityPicker
                    .pickerStyle(.inline)
            } else {
                responsibilityPicker
                    .pickerStyle(.segmented)
            }

            if draft.responsibilityKind == .category {
                Picker("Category", selection: $draft.category) {
                    ForEach(LaundryCategoryDraft.allCases) { category in
                        Text(category.title).tag(category)
                    }
                }
                .foregroundStyle(LaundryTheme.ink)

                if draft.category == .other {
                    TextField("Category name", text: $draft.responsibilityName)
                        .textInputAutocapitalization(.sentences)
                        .accessibilityHint(
                            String(localized: "Required. Name this laundry category to continue.")
                        )
                }
            } else {
                TextField("Person’s name", text: $draft.responsibilityName)
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
                    .accessibilityHint(
                        String(localized: "Required. Enter whose laundry this companion represents.")
                    )
            }
        } header: {
            Text("Laundry responsibility")
                .foregroundStyle(LaundryTheme.secondaryInk)
        } footer: {
            Text("This is the laundry your companion helps you care for.")
                .foregroundStyle(LaundryTheme.secondaryInk)
        }
    }

    private var responsibilityPicker: some View {
        Picker("Represents", selection: $draft.responsibilityKind) {
            Text("Laundry category").tag(LaundryResponsibilityKindDraft.category)
            Text("A person").tag(LaundryResponsibilityKindDraft.person)
        }
    }
}

struct PetCadenceSection: View {
    @Binding var cadence: PetCadenceDraft

    var body: some View {
        Section {
            Picker("Care rhythm", selection: $cadence.kind) {
                ForEach(PetCadenceKindDraft.allCases) { kind in
                    Text(kind.title).tag(kind)
                }
            }
            .foregroundStyle(LaundryTheme.ink)

            switch cadence.kind {
            case .everyFewDays:
                Stepper(value: $cadence.intervalDays, in: 1...30) {
                    LabeledContent {
                        Text(cadence.summary)
                            .foregroundStyle(LaundryTheme.secondaryInk)
                    } label: {
                        Text("Repeat")
                    }
                }
                .accessibilityValue(cadence.summary)
            case .weekly:
                Picker("Day", selection: $cadence.weekday) {
                    ForEach(Array(Calendar.current.weekdaySymbols.enumerated()), id: \.offset) { index, weekday in
                        Text(weekday).tag(index + 1)
                    }
                }
                .foregroundStyle(LaundryTheme.ink)
            case .asNeeded:
                Label("No automatic due date", systemImage: "calendar.badge.minus")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }
        } header: {
            Text("Care rhythm")
                .foregroundStyle(LaundryTheme.secondaryInk)
        } footer: {
            Text(footerText)
                .foregroundStyle(LaundryTheme.secondaryInk)
        }
    }

    private var footerText: String {
        cadence.kind == .asNeeded
            ? String(localized: "Start a load whenever this laundry is ready.")
            : String(
                localized: "After you finish a load, this rhythm determines when the companion is ready for care again."
            )
    }
}

private struct PetRoutineSelectionView: View {
    @Binding var draft: PetEditorDraft
    @State private var showsCustomEditor: Bool = false

    var body: some View {
        RoutinePickerView(
            selectedTemplate: draft.routineTemplate,
            customRoutine: draft.routine,
            onSelectTemplate: selectTemplate,
            onEditCustom: { showsCustomEditor = true }
        )
        .sheet(isPresented: $showsCustomEditor) {
            NavigationStack {
                RoutineEditorView(
                    initialDraft: draft.routine,
                    onCancel: { showsCustomEditor = false },
                    onSave: { updatedRoutine in
                        draft.routineTemplate = .custom
                        draft.routine = updatedRoutine
                        showsCustomEditor = false
                    }
                )
            }
            .tint(LaundryTheme.accent)
        }
    }

    private func selectTemplate(_ template: RoutineTemplate) {
        draft.routineTemplate = template
        if template == .custom {
            if draft.routine.name == RoutineTemplate.washDryPutAway.title
                || draft.routine.name == RoutineTemplate.washHangDryPutAway.title
                || draft.routine.name == RoutineTemplate.washDry.title {
                draft.routine = template.makeDraft()
            }
            showsCustomEditor = true
        } else {
            draft.routine = template.makeDraft()
        }
    }
}
