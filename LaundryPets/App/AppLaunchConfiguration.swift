#if DEBUG
import Foundation

nonisolated enum AppSeedScenario: String, Equatable, Sendable {
    case settled
    case due
    case timing
    case cycle
    case history
    case multiple
    case longContent
}

nonisolated enum AppInitialTab: String, Equatable, Sendable {
    case home
    case history
    case settings
}

nonisolated struct AppLaunchConfiguration: Sendable {
    let usesEphemeralStore: Bool
    let disablesHaptics: Bool
    let seedScenario: AppSeedScenario?
    let initialTab: AppInitialTab?
    let testingNotificationStatus: NotificationAuthorizationStatus
    let seedsCorruptSettings: Bool
    let externalLinksOverride: AppExternalLinks?

    static func current(arguments: [String] = ProcessInfo.processInfo.arguments) -> Self {
        let usesEphemeralStore: Bool
        let disablesHaptics: Bool
        let seedScenario: AppSeedScenario?
        let initialTab: AppInitialTab?
        let testingNotificationStatus: NotificationAuthorizationStatus
        let seedsCorruptSettings: Bool
        let externalLinksOverride: AppExternalLinks?

        let isUITesting = arguments.contains("-ui-testing")
        if let keyIndex = arguments.firstIndex(of: "-seed-scenario"),
           arguments.indices.contains(keyIndex + 1) {
            seedScenario = AppSeedScenario(rawValue: arguments[keyIndex + 1])
        } else {
            seedScenario = nil
        }
        if let keyIndex = arguments.firstIndex(of: "-initial-tab"),
           arguments.indices.contains(keyIndex + 1) {
            initialTab = AppInitialTab(rawValue: arguments[keyIndex + 1])
        } else {
            initialTab = nil
        }
        if isUITesting,
           let keyIndex = arguments.firstIndex(of: "-notification-status"),
           arguments.indices.contains(keyIndex + 1) {
            testingNotificationStatus = NotificationAuthorizationStatus(
                rawValue: arguments[keyIndex + 1]
            ) ?? .notDetermined
        } else {
            testingNotificationStatus = .notDetermined
        }
        seedsCorruptSettings = isUITesting && arguments.contains("-seed-corrupt-settings")
        if isUITesting {
            externalLinksOverride = AppExternalLinks(
                privacyPolicyURL: urlArgument(
                    named: "-privacy-policy-url",
                    in: arguments
                ),
                supportURL: urlArgument(
                    named: "-support-url",
                    in: arguments
                )
            )
        } else {
            externalLinksOverride = nil
        }
        usesEphemeralStore = isUITesting || seedScenario != nil
        disablesHaptics = isUITesting || arguments.contains("-disable-animations")

        return AppLaunchConfiguration(
            usesEphemeralStore: usesEphemeralStore,
            disablesHaptics: disablesHaptics,
            seedScenario: seedScenario,
            initialTab: initialTab,
            testingNotificationStatus: testingNotificationStatus,
            seedsCorruptSettings: seedsCorruptSettings,
            externalLinksOverride: externalLinksOverride
        )
    }

    private static func urlArgument(named name: String, in arguments: [String]) -> URL? {
        guard
            let index = arguments.firstIndex(of: name),
            arguments.indices.contains(index + 1)
        else {
            return nil
        }

        return URL(string: arguments[index + 1])
    }
}
#endif
