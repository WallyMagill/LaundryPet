import UIKit

nonisolated enum HapticEvent: Sendable {
    case selection
    case cycleStarted
    case stepCompleted
    case cycleCompleted
    case gentleWarning
}

@MainActor
protocol HapticsClient: Sendable {
    func play(_ event: HapticEvent, preferences: AppPreferences)
}

@MainActor
final class LiveHapticsClient: HapticsClient {
    func play(_ event: HapticEvent, preferences: AppPreferences) {
        guard preferences.hapticsEnabled else { return }

        switch event {
        case .selection:
            let generator = UISelectionFeedbackGenerator()
            generator.prepare()
            generator.selectionChanged()
        case .cycleStarted:
            let generator = UIImpactFeedbackGenerator(style: .soft)
            generator.prepare()
            generator.impactOccurred(intensity: 0.75)
        case .stepCompleted:
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.prepare()
            generator.impactOccurred(intensity: 0.8)
        case .cycleCompleted:
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(.success)
        case .gentleWarning:
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(.warning)
        }
    }
}

@MainActor
struct NoopHapticsClient: HapticsClient {
    func play(_ event: HapticEvent, preferences: AppPreferences) {}
}
