import SwiftUI
import UIKit

struct PetManagementView: View {
    let pets: [PetSummaryPresentation]
    let onAdd: () -> Void
    let onEdit: (UUID) -> Void
    let onDelete: @MainActor (UUID) async throws -> Void

    @State private var pendingDeletion: PetSummaryPresentation?
    @State private var deletingPetID: UUID?
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if pets.isEmpty {
                ContentUnavailableView {
                    Label("No companions yet", systemImage: "tshirt")
                } description: {
                    Text("Create one companion for the laundry you want help keeping up with.")
                        .foregroundStyle(LaundryTheme.secondaryInk)
                } actions: {
                    Button("Create a Companion", systemImage: "plus", action: onAdd)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .accessibilityIdentifier("pets.createFirst")
                }
            } else {
                List {
                    Section {
                        ForEach(pets) { pet in
                            Button {
                                onEdit(pet.id)
                            } label: {
                                PetManagementRow(pet: pet, isBusy: deletingPetID == pet.id)
                            }
                            .buttonStyle(.plain)
                            .disabled(deletingPetID != nil)
                            .accessibilityIdentifier("pets.row.\(pet.id.uuidString.lowercased())")
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                if pet.canDelete {
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        pendingDeletion = pet
                                    }
                                }
                            }
                            .accessibilityHint(String(localized: "Opens companion settings"))
                        }
                    } header: {
                        Text(companionsHeader)
                            .foregroundStyle(LaundryTheme.secondaryInk)
                    } footer: {
                        if pets.count == 1 {
                            Text("One companion is a complete Laundry Pets experience. Add another only when it represents a distinct laundry responsibility.")
                                .foregroundStyle(LaundryTheme.secondaryInk)
                        } else {
                            Text("Each companion can run one laundry routine at a time.")
                                .foregroundStyle(LaundryTheme.secondaryInk)
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Companions")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Add Companion", systemImage: "plus", action: onAdd)
                    .disabled(deletingPetID != nil)
                    .accessibilityIdentifier("pets.add")
            }
        }
        .confirmationDialog(
            deletionConfirmationTitle,
            isPresented: deletionDialogBinding,
            titleVisibility: .visible
        ) {
            Button("Delete Companion", role: .destructive) {
                deletePendingPet()
            }
            Button("Cancel", role: .cancel) {
                pendingDeletion = nil
            }
        } message: {
            Text("Its routine and history will be removed from this iPhone. This can’t be undone.")
        }
        .alert("Companion wasn’t deleted", isPresented: errorAlertBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? String(localized: "Please try again."))
        }
    }

    private var companionsHeader: String {
        pets.count == 1
            ? String(localized: "Your companion")
            : String(localized: "Your companions")
    }

    private var deletionConfirmationTitle: String {
        guard let companionName = pendingDeletion?.companionName else {
            return String(localized: "Delete this companion?")
        }
        return String(localized: "Delete \(companionName)?")
    }

    private var deletionDialogBinding: Binding<Bool> {
        Binding(
            get: { pendingDeletion != nil },
            set: { isPresented in
                if !isPresented {
                    pendingDeletion = nil
                }
            }
        )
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

    private func deletePendingPet() {
        guard let pet = pendingDeletion, deletingPetID == nil else { return }
        pendingDeletion = nil
        deletingPetID = pet.id
        UIAccessibility.post(
            notification: .announcement,
            argument: String(localized: "Deleting \(pet.companionName)")
        )

        Task { @MainActor in
            do {
                try await onDelete(pet.id)
                UIAccessibility.post(
                    notification: .announcement,
                    argument: String(localized: "Deleted \(pet.companionName)")
                )
            } catch {
                errorMessage = error.localizedDescription
                UIAccessibility.post(
                    notification: .announcement,
                    argument: String(localized: "\(pet.companionName) wasn’t deleted")
                )
            }
            deletingPetID = nil
        }
    }
}
private struct PetManagementRow: View {
    let pet: PetSummaryPresentation
    let isBusy: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(pet.characterAssetName)
                .resizable()
                .scaledToFit()
                .frame(width: 58, height: 58)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(pet.companionName)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    if pet.hasActiveCycle {
                        Image(systemName: "timer")
                            .foregroundStyle(.tint)
                            .accessibilityLabel(String(localized: "Routine in progress"))
                    }
                }
                Text(pet.laundryLabel)
                    .font(.subheadline)
                    .foregroundStyle(LaundryTheme.secondaryInk)
                Text(pet.careSummary)
                    .font(.caption)
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }

            Spacer(minLength: 8)

            if isBusy {
                ProgressView()
                    .accessibilityLabel(String(localized: "Deleting companion"))
            } else {
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 72)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        switch (pet.hasActiveCycle, isBusy) {
        case (true, true):
            String(
                localized: "\(pet.companionName), \(pet.laundryLabel), \(pet.careSummary), Routine in progress, Deleting companion"
            )
        case (true, false):
            String(
                localized: "\(pet.companionName), \(pet.laundryLabel), \(pet.careSummary), Routine in progress"
            )
        case (false, true):
            String(
                localized: "\(pet.companionName), \(pet.laundryLabel), \(pet.careSummary), Deleting companion"
            )
        case (false, false):
            String(localized: "\(pet.companionName), \(pet.laundryLabel), \(pet.careSummary)")
        }
    }
}
