import SwiftUI

struct HistoryDetailView: View {
    let entry: HistoryEntryPresentation

    var body: some View {
        Form {
            Section {
                detailValue("Laundry", value: entry.laundryLabel)
                detailValue("Companion", value: entry.companionName)
                detailValue("Routine", value: entry.routineName)
                detailValue("Result", value: entry.outcome.title)
            }

            Section {
                LabeledContent("Started") {
                    Text(entry.startedAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                        .foregroundStyle(LaundryTheme.secondaryInk)
                }
                LabeledContent("Finished") {
                    Text(entry.endedAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                        .foregroundStyle(LaundryTheme.secondaryInk)
                }
                detailValue(
                    "Total elapsed",
                    value: LaundryDurationFormatter.string(from: entry.elapsedTime)
                )
            } header: {
                Text("Timing")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }

            Section {
                ForEach(entry.steps) { step in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(step.name)
                                .font(.body.weight(.medium))
                            Spacer(minLength: 12)
                            Text(stepDuration(step))
                                .foregroundStyle(LaundryTheme.secondaryInk)
                        }

                        Text(stepKindLabel(step))
                            .font(.caption)
                            .foregroundStyle(LaundryTheme.secondaryInk)
                    }
                    .frame(minHeight: LaundryTheme.minimumTouchTarget)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(stepAccessibilityLabel(step))
                }
            } header: {
                Text("Steps")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            } footer: {
                if entry.outcome == .cancelled {
                    Text("This routine ended before every step was completed. Nothing was added to the completion streak.")
                        .foregroundStyle(LaundryTheme.secondaryInk)
                }
            }
        }
        .navigationTitle(entry.laundryLabel)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func stepDuration(_ step: HistoryStepPresentation) -> String {
        if let elapsed = step.elapsedTime {
            return LaundryDurationFormatter.string(from: elapsed)
        }
        if let planned = step.plannedDuration {
            return String(localized: "Planned \(LaundryDurationFormatter.string(from: planned))")
        }
        return String(localized: "Confirmed")
    }

    private func stepKindLabel(_ step: HistoryStepPresentation) -> String {
        step.wasTimed
            ? String(localized: "Timed step")
            : String(localized: "Manual step")
    }

    private func stepAccessibilityLabel(_ step: HistoryStepPresentation) -> String {
        let duration: String = stepDuration(step)
        return step.wasTimed
            ? String(localized: "\(step.name), timed, \(duration)")
            : String(localized: "\(step.name), manual, \(duration)")
    }

    private func detailValue(
        _ title: LocalizedStringKey,
        value: String
    ) -> some View {
        LabeledContent {
            Text(value)
                .foregroundStyle(LaundryTheme.secondaryInk)
        } label: {
            Text(title)
        }
    }
}
