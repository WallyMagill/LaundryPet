import SwiftUI
import UIKit

struct HistoryView: View {
    let state: HistoryViewState
    let onRetry: () -> Void
    let onSelectEntry: (UUID) -> Void

    var body: some View {
        Group {
            switch state {
            case .loading:
                ProgressView("Loading history…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case let .failed(message):
                ContentUnavailableView {
                    Label("History isn’t available", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                        .foregroundStyle(LaundryTheme.secondaryInk)
                } actions: {
                    Button("Try Again", systemImage: "arrow.clockwise", action: onRetry)
                        .buttonStyle(.borderedProminent)
                }
            case let .loaded(presentation) where presentation.entries.isEmpty:
                ContentUnavailableView {
                    Label("No completed loads yet", systemImage: "clock.arrow.circlepath")
                } description: {
                    Text("Finished laundry routines will appear here with their steps and timing.")
                        .foregroundStyle(LaundryTheme.secondaryInk)
                }
            case let .loaded(presentation):
                historyList(presentation)
            }
        }
        .navigationTitle("History")
        .onChange(of: state) { _, _ in
            Task { @MainActor in
                await Task.yield()
                UIAccessibility.post(notification: .screenChanged, argument: nil)
            }
        }
    }

    private func historyList(_ presentation: HistoryPresentation) -> some View {
        List {
            Section {
                LabeledContent {
                    Text(presentation.completedLoadCount, format: .number)
                        .foregroundStyle(LaundryTheme.secondaryInk)
                } label: {
                    Text("Completed loads")
                }
                LabeledContent {
                    Text(streakText(presentation.currentStreak))
                        .foregroundStyle(LaundryTheme.secondaryInk)
                } label: {
                    Text("Care streak")
                }
                if let average = presentation.averageElapsedTime {
                    LabeledContent {
                        Text(LaundryDurationFormatter.string(from: average))
                            .foregroundStyle(LaundryTheme.secondaryInk)
                    } label: {
                        Text("Typical finish time")
                    }
                }
            } header: {
                Text("At a glance")
                    .foregroundStyle(LaundryTheme.secondaryInk)
            }

            ForEach(groupedEntries(presentation.entries), id: \.month) { group in
                Section {
                    ForEach(group.entries) { entry in
                        Button {
                            onSelectEntry(entry.id)
                        } label: {
                            HistoryRow(
                                entry: entry,
                                showsPetName: presentation.showsPetNames
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("history.entry.\(entry.id.uuidString.lowercased())")
                        .accessibilityHint(String(localized: "Opens load details"))
                    }
                } header: {
                    Text(group.month.formatted(.dateTime.month(.wide).year()))
                        .foregroundStyle(LaundryTheme.secondaryInk)
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func streakText(_ streak: Int) -> String {
        switch streak {
        case 0:
            String(localized: "Ready for the next load")
        case 1:
            String(localized: "1 load in rhythm")
        default:
            String(localized: "\(streak) loads in rhythm")
        }
    }

    private func groupedEntries(_ entries: [HistoryEntryPresentation]) -> [HistoryMonthGroup] {
        let calendar: Calendar = Calendar.autoupdatingCurrent
        let groups: [Date: [HistoryEntryPresentation]] = Dictionary(grouping: entries) { entry in
            let components: DateComponents = calendar.dateComponents([.year, .month], from: entry.endedAt)
            return calendar.date(from: components) ?? entry.endedAt
        }

        return groups
            .map { month, values in
                HistoryMonthGroup(
                    month: month,
                    entries: values.sorted { $0.endedAt > $1.endedAt }
                )
            }
            .sorted { $0.month > $1.month }
    }
}

private struct HistoryMonthGroup {
    let month: Date
    let entries: [HistoryEntryPresentation]
}

private struct HistoryRow: View {
    let entry: HistoryEntryPresentation
    let showsPetName: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.outcome.systemImage)
                .font(.title3)
                .foregroundStyle(
                    entry.outcome == .completed ? LaundryTheme.accent : LaundryTheme.secondaryInk
                )
                .frame(width: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.laundryLabel)
                    .font(.headline)
                    .foregroundStyle(.primary)

                if showsPetName {
                    Text(entry.companionName)
                        .font(.subheadline)
                        .foregroundStyle(LaundryTheme.secondaryInk)
                }

                HStack(spacing: 6) {
                    Text(entry.endedAt, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                    Text("·")
                        .accessibilityHidden(true)
                    Text(LaundryDurationFormatter.string(from: entry.elapsedTime))
                }
                .font(.subheadline)
                .foregroundStyle(LaundryTheme.secondaryInk)
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 58)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        let date: String = entry.endedAt.formatted(date: .abbreviated, time: .omitted)
        let duration: String = LaundryDurationFormatter.string(from: entry.elapsedTime)
        if showsPetName {
            return String(
                localized: "\(entry.laundryLabel), \(entry.companionName), \(entry.outcome.title) \(date), \(duration)"
            )
        }
        return String(
            localized: "\(entry.laundryLabel), \(entry.outcome.title) \(date), \(duration)"
        )
    }
}

enum LaundryDurationFormatter {
    static func string(from timeInterval: TimeInterval) -> String {
        let seconds: Int = max(0, Int(timeInterval.rounded()))
        return Duration.seconds(seconds).formatted(
            .units(allowed: [.hours, .minutes], width: .abbreviated, maximumUnitCount: 2)
        )
    }
}
