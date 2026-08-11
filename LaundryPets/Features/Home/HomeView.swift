/*
 THESIS: One cared-for companion owns the home; this refuses a dashboard of equal cards.
 OWN-WORLD: Bright care-weather fields, deep-ink line work, tactile textile art, and one sun-yellow action.
 STORY: See who needs care, understand the exact laundry state, take the next physical action, then see progress.
 FIRST VIEWPORT: Native title, half-screen Pet Horizon, forecast band, primary action, and visible routine route.
 FORM: Domestic Weather Station, grounded direction 3, seed 31ec0fca.
 FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, and DESIGN.md
 */

import SwiftUI
import UIKit

struct HomeView: View {
    let presentation: HomeScreenPresentation
    let onSelectPet: (UUID) -> Void
    let onAddPet: () -> Void
    let onOpenPet: (UUID) -> Void
    let onPrimaryAction: (HomePrimaryActionKind) -> Void
    let onAddTime: () -> Void
    let onCancelCycle: () -> Void
    let onShowHistory: () -> Void
    let onRefresh: () async -> Void

    @State private var showsCancelConfirmation = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let pet = presentation.selectedPet {
                populatedHome(pet: pet)
            } else {
                EmptyHomeView(onAddPet: onAddPet)
            }
        }
        .background(LaundryTheme.canvas)
        .navigationTitle("Laundry Pets")
        .navigationBarTitleDisplayMode(dynamicTypeSize.isAccessibilitySize ? .inline : .large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add Pet", systemImage: "plus", action: onAddPet)
                    .accessibilityHint("Create another laundry companion")
            }
        }
        .confirmationDialog(
            "End \(presentation.selectedPet?.name ?? "this companion")’s cycle?",
            isPresented: $showsCancelConfirmation,
            titleVisibility: .visible
        ) {
            Button("End Cycle", role: .destructive, action: onCancelCycle)
            Button("Keep Going", role: .cancel) {}
        } message: {
            Text("The current progress will stay in History as ended early.")
        }
        .onChange(of: presentation.progressMessage) { _, message in
            guard let message else { return }
            UIAccessibility.post(notification: .announcement, argument: message)
        }
        .onChange(of: presentation.announcement?.id) { _, _ in
            guard let message = presentation.announcement?.message else { return }
            UIAccessibility.post(notification: .announcement, argument: message)
        }
        .onChange(of: presentation.statusTitle) { previous, current in
            guard previous != current, !presentation.isWorking else { return }
            UIAccessibility.post(
                notification: .announcement,
                argument: String(localized: "\(current). \(presentation.statusDetail)")
            )
        }
    }

    private func populatedHome(pet: HomePetPresentation) -> some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                petHorizon(pet: pet)
                statusBand
                primaryActionSection
                RoutineRouteView(stages: presentation.stages)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 24)
                progressSection
            }
        }
        .refreshable {
            await onRefresh()
        }
    }

    @ViewBuilder
    private func petHorizon(pet: HomePetPresentation) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            accessibilityPetHorizon(pet: pet)
        } else {
            standardPetHorizon(pet: pet)
        }
    }

    private func standardPetHorizon(pet: HomePetPresentation) -> some View {
        VStack(spacing: 8) {
            petSelector(pet: pet)
                .padding(.horizontal, 20)

            Spacer(minLength: 0)
            characterArtwork
        }
        .padding(.top, horizonTopPadding)
        .padding(.bottom, 6)
        .frame(minHeight: horizonHeight)
        .background {
            WeatherScene(conditions: weatherConditions) {
                EmptyView()
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(pet.name), \(pet.laundryLabel). \(presentation.statusTitle)")
        .accessibilityIdentifier("home.petHorizon")
    }

    private func accessibilityPetHorizon(pet: HomePetPresentation) -> some View {
        VStack(spacing: 0) {
            petSelector(pet: pet)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LaundryTheme.canvas)

            WeatherScene(conditions: weatherConditions) {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    characterArtwork
                        .padding(.bottom, 8)
                }
            }
            .frame(height: accessibilityArtworkHeight)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.petHorizon")
    }

    private var characterArtwork: some View {
        ZStack {
            Image(presentation.careState.characterAssetName)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 330, maxHeight: characterMaximumHeight)
                .id(presentation.careState.characterAssetName)
                .accessibilityHidden(true)
                .transition(characterTransition)
        }
        .animation(
            reduceMotion ? .easeInOut(duration: 0.2) : .easeInOut(duration: 0.32),
            value: presentation.careState
        )
    }

    @ViewBuilder
    private func petSelector(pet: HomePetPresentation) -> some View {
        if presentation.pets.count > 1 {
            Menu {
                ForEach(presentation.pets) { candidate in
                    Button {
                        onSelectPet(candidate.id)
                    } label: {
                        if candidate.id == pet.id {
                            Label(candidate.name, systemImage: "checkmark")
                        } else {
                            Text(candidate.name)
                        }
                    }
                }

                Divider()
                Button("Manage Pets", systemImage: "slider.horizontal.3") {
                    onOpenPet(pet.id)
                }
            } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(pet.name)
                            .font(.title2.weight(.bold))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("home.petName")
                        Text(pet.laundryLabel)
                            .font(.subheadline)
                            .foregroundStyle(petDetailColor)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("home.petResponsibility")
                    }
                    .layoutPriority(1)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(petPrimaryColor)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("home.petSelector")
        } else {
            Button {
                onOpenPet(pet.id)
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(pet.name)
                            .font(.title2.weight(.bold))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("home.petName")
                        Text(pet.laundryLabel)
                            .font(.subheadline)
                            .foregroundStyle(petDetailColor)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("home.petResponsibility")
                    }
                    .layoutPriority(1)
                    Spacer()
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                }
                .foregroundStyle(petPrimaryColor)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Manage \(pet.name)")
            .accessibilityValue(pet.laundryLabel)
            .accessibilityIdentifier("home.petSelector")
        }
    }

    private var statusBand: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                verticalStatusLayout
            } else {
                ViewThatFits(in: .horizontal) {
                    horizontalStatusLayout
                    verticalStatusLayout
                }
            }
        }
        .foregroundStyle(LaundryTheme.cloud)
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(LaundryTheme.deepSky)
        .accessibilityElement(children: .contain)
    }

    private var horizontalStatusLayout: some View {
        HStack(spacing: 14) {
            statusIcon
            horizontalStatusCopy
                .layoutPriority(1)
            Spacer(minLength: 8)

            if let deadline = presentation.deadline {
                CountdownText(deadline: deadline)
            }
        }
    }

    private var verticalStatusLayout: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                statusIcon
                verticalStatusCopy
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let deadline = presentation.deadline {
                CountdownText(deadline: deadline)
                    .padding(.leading, 46)
            }
        }
    }

    private var statusIcon: some View {
        Image(systemName: statusSymbol)
            .font(.title2.weight(.semibold))
            .frame(width: 32)
            .accessibilityHidden(true)
    }

    private var horizontalStatusCopy: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(presentation.statusTitle)
                .font(.headline)
                .fixedSize(horizontal: true, vertical: true)
            Text(presentation.statusDetail)
                .font(.subheadline)
                .foregroundStyle(LaundryTheme.cloud)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(presentation.statusTitle). \(presentation.statusDetail)")
    }

    private var verticalStatusCopy: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(presentation.statusTitle)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            Text(presentation.statusDetail)
                .font(.subheadline)
                .foregroundStyle(LaundryTheme.cloud)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(presentation.statusTitle). \(presentation.statusDetail)")
    }

    @ViewBuilder
    private var primaryActionSection: some View {
        if presentation.primaryAction != nil
            || presentation.canAddTime
            || presentation.canCancelCycle {
            VStack(spacing: 12) {
                if let progressMessage = presentation.progressMessage {
                    ProgressView(progressMessage)
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: LaundryTheme.minimumTouchTarget)
                        .accessibilityElement(children: .combine)
                }

                if let action = presentation.primaryAction {
                    Button {
                        onPrimaryAction(action.kind)
                    } label: {
                        Label(action.title, systemImage: action.symbolName)
                    }
                    .buttonStyle(PrimaryActionButtonStyle())
                    .disabled(!action.isEnabled || presentation.isWorking)
                }

                if presentation.canAddTime || presentation.canCancelCycle {
                    HStack(spacing: 10) {
                        if presentation.canAddTime {
                            Button("Add 10 Minutes", systemImage: "plus.circle", action: onAddTime)
                                .frame(minHeight: LaundryTheme.minimumTouchTarget)
                                .disabled(presentation.isWorking)
                        }

                        if presentation.canAddTime && presentation.canCancelCycle {
                            Spacer()
                        }

                        if presentation.canCancelCycle {
                            Button("Cancel Cycle", systemImage: "xmark.circle", role: .destructive) {
                                showsCancelConfirmation = true
                            }
                                .frame(minHeight: LaundryTheme.minimumTouchTarget)
                                .foregroundStyle(LaundryTheme.destructive)
                                .disabled(presentation.isWorking)
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
        }
    }

    @ViewBuilder
    private var progressSection: some View {
        if presentation.historySummary != nil || presentation.streakSummary != nil {
            Button(action: onShowHistory) {
                HStack(spacing: 14) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.title2)
                        .foregroundStyle(LaundryTheme.accent)
                        .frame(width: 32)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 3) {
                        if let historySummary = presentation.historySummary {
                            Text(historySummary)
                                .font(.body.weight(.semibold))
                        }
                        if let streakSummary = presentation.streakSummary {
                            Text(streakSummary)
                                .font(.subheadline)
                                .foregroundStyle(LaundryTheme.secondaryInk)
                        }
                    }
                    .foregroundStyle(LaundryTheme.ink)

                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
            .accessibilityHint("Open care history")
        }
    }

    private var weatherConditions: WeatherConditions {
        switch presentation.careState {
        case .settled, .celebrating:
            .clear
        case .due:
            .overcast
        case .timing:
            .breezy
        case .awaitingAction:
            .overcast
        }
    }

    private var statusSymbol: String {
        switch presentation.careState {
        case .settled:
            "sun.max.fill"
        case .due:
            "cloud.sun.fill"
        case .timing:
            "timer"
        case .awaitingAction:
            "bell.badge.fill"
        case .celebrating:
            "sparkles"
        }
    }

    private var petPrimaryColor: Color {
        dynamicTypeSize.isAccessibilitySize ? LaundryTheme.ink : LaundryTheme.cloud
    }

    private var petDetailColor: Color {
        dynamicTypeSize.isAccessibilitySize ? LaundryTheme.secondaryInk : LaundryTheme.horizonDetail
    }

    private var accessibilityArtworkHeight: CGFloat { 230 }

    private var horizonHeight: CGFloat {
        if dynamicTypeSize.isAccessibilitySize {
            return 320
        }
        switch presentation.careState {
        case .timing, .awaitingAction:
            return 285
        case .settled, .due, .celebrating:
            return 370
        }
    }

    private var horizonTopPadding: CGFloat {
        horizonHeight * 0.08
    }

    private var characterMaximumHeight: CGFloat {
        if dynamicTypeSize.isAccessibilitySize {
            return 190
        }
        return presentation.careState == .timing || presentation.careState == .awaitingAction
            ? 220
            : 300
    }

    private var characterTransition: AnyTransition {
        if reduceMotion {
            return .opacity
        }
        return .opacity.combined(with: .scale(scale: 0.98))
    }
}

private struct EmptyHomeView: View {
    let onAddPet: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                WeatherScene(conditions: .clear) {
                    Image("TumbleSettled")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 320, maxHeight: 300)
                        .accessibilityHidden(true)
                }
                .frame(height: 360)

                VStack(spacing: 14) {
                    Text("Meet the companion behind your laundry")
                        .font(.title2.weight(.bold))
                        .multilineTextAlignment(.center)
                    Text("Create a pet for towels, sheets, everyday clothes, or someone you care for. Laundry becomes their routine—and yours.")
                        .font(.body)
                        .foregroundStyle(LaundryTheme.secondaryInk)
                        .multilineTextAlignment(.center)
                    Button("Create Your Laundry Pet", systemImage: "plus", action: onAddPet)
                        .buttonStyle(PrimaryActionButtonStyle())
                        .padding(.top, 8)
                }
                .padding(24)
            }
        }
    }
}

private struct CountdownText: View {
    let deadline: Date

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let seconds = max(0, Int(deadline.timeIntervalSince(context.date).rounded(.up)))
            Text(formatted(seconds: seconds))
                .font(.title3.weight(.bold).monospacedDigit())
                .contentTransition(.numericText(countsDown: true))
                .accessibilityLabel("Time remaining")
                .accessibilityValue(accessibilityText(seconds: seconds))
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private func formatted(seconds: Int) -> String {
        let hours = seconds / 3_600
        let minutes = (seconds % 3_600) / 60
        let remainingSeconds = seconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, remainingSeconds)
        }
        return String(format: "%d:%02d", minutes, remainingSeconds)
    }

    private func accessibilityText(seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
    }
}

private struct RoutineRouteView: View {
    let stages: [HomeStagePresentation]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("This cycle")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            ViewThatFits(in: .horizontal) {
                horizontalRoute
                verticalRoute
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var horizontalRoute: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(Array(stages.enumerated()), id: \.element.id) { index, stage in
                StageMarker(stage: stage)
                if index < stages.count - 1 {
                    Rectangle()
                        .fill(connectorColor(after: stage))
                        .frame(minWidth: 12, maxWidth: .infinity, minHeight: 2, maxHeight: 2)
                        .padding(.top, 18)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private var verticalRoute: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(stages) { stage in
                HStack(spacing: 12) {
                    stageIcon(stage)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stage.title)
                            .font(.body.weight(stage.status == .current ? .semibold : .regular))
                        if let detail = stage.detail {
                            Text(detail)
                                .font(.caption)
                                .foregroundStyle(LaundryTheme.secondaryInk)
                        }
                    }
                    Spacer()
                    Text(statusLabel(stage.status))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(
                            stage.status == .current ? LaundryTheme.accent : LaundryTheme.secondaryInk
                        )
                }
                .frame(minHeight: LaundryTheme.minimumTouchTarget)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(stage.accessibilitySummary)
            }
        }
    }

    private func connectorColor(after stage: HomeStagePresentation) -> Color {
        stage.status == .completed ? LaundryTheme.accent : Color.secondary.opacity(0.28)
    }

    @ViewBuilder
    private func stageIcon(_ stage: HomeStagePresentation) -> some View {
        Image(systemName: stage.status == .completed ? "checkmark" : stage.symbolName)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(
                stage.status == .current ? LaundryTheme.actionInk : LaundryTheme.secondaryInk
            )
            .frame(width: 36, height: 36)
            .background(
                Circle()
                    .fill(stage.status == .current ? LaundryTheme.sun : LaundryTheme.secondaryCanvas)
            )
    }

    private func statusLabel(_ status: HomeStageStatus) -> String {
        switch status {
        case .completed:
            String(localized: "Done")
        case .current:
            String(localized: "Now")
        case .upcoming:
            String(localized: "Next")
        }
    }
}

private struct StageMarker: View {
    let stage: HomeStagePresentation

    var body: some View {
        VStack(spacing: 7) {
            Image(systemName: stage.status == .completed ? "checkmark" : stage.symbolName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(
                    stage.status == .current ? LaundryTheme.actionInk : LaundryTheme.secondaryInk
                )
                .frame(width: 36, height: 36)
                .background(
                    Circle()
                        .fill(stage.status == .current ? LaundryTheme.sun : LaundryTheme.secondaryCanvas)
                )
            Text(stage.title)
                .font(.caption.weight(stage.status == .current ? .semibold : .regular))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: true, vertical: false)
            if let detail = stage.detail {
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(LaundryTheme.secondaryInk)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(stage.accessibilitySummary)
    }

}

private extension HomeStagePresentation {
    var accessibilitySummary: String {
        let statusLabel: String
        switch status {
        case .completed:
            statusLabel = String(localized: "completed")
        case .current:
            statusLabel = String(localized: "current step")
        case .upcoming:
            statusLabel = String(localized: "upcoming")
        }
        if let detail {
            return String(localized: "\(title), \(detail), \(statusLabel)")
        }
        return String(localized: "\(title), \(statusLabel)")
    }
}
