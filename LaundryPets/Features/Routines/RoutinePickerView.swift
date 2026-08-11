import SwiftUI

struct RoutinePickerView: View {
    let selectedTemplate: RoutineTemplate
    let customRoutine: RoutineEditorDraft
    let onSelectTemplate: (RoutineTemplate) -> Void
    let onEditCustom: () -> Void

    var body: some View {
        List {
            Section {
                ForEach(RoutineTemplate.allCases) { template in
                    Button {
                        onSelectTemplate(template)
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Image(systemName: template.systemImage)
                                .frame(width: 24)
                                .foregroundStyle(LaundryTheme.ink)
                                .accessibilityHidden(true)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(template.title)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(.primary)
                                Text(template == .custom ? customRoutine.stepSummary : template.detail)
                                    .font(.subheadline)
                                    .foregroundStyle(LaundryTheme.secondaryInk)
                                    .multilineTextAlignment(.leading)
                            }

                            Spacer(minLength: 8)

                            if selectedTemplate == template {
                                Image(systemName: "checkmark")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(.tint)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(minHeight: LaundryTheme.minimumTouchTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("routine.template.\(template.rawValue)")
                    .accessibilityLabel(template.title)
                    .accessibilityValue(selectionStatus(for: template))
                    .accessibilityHint(accessibilityHint(for: template))
                }
            } header: {
                Text("Choose a routine")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            } footer: {
                Text("You can change this later. Timers remind you when a step is ready; physical steps always wait for your confirmation.")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }

            if selectedTemplate == .custom {
                Section {
                    Button("Edit Custom Routine", systemImage: "pencil", action: onEditCustom)
                } footer: {
                    Text(customRoutine.stepSummary)
                        .foregroundStyle(LaundryTheme.secondaryInk)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Laundry routine")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func accessibilityHint(for template: RoutineTemplate) -> String {
        guard template == .custom else { return template.detail }
        return String(
            localized: "Choose your own ordered steps. Current steps: \(customRoutine.stepSummary)"
        )
    }

    private func selectionStatus(for template: RoutineTemplate) -> String {
        selectedTemplate == template
            ? String(localized: "Selected")
            : String(localized: "Not selected")
    }
}
