import Foundation

@MainActor
enum AppBootstrap {
    static func makeModel() throws -> AppModel {
        #if DEBUG
        try makeDebugModel()
        #else
        try makeReleaseModel()
        #endif
    }

    #if DEBUG
    private static func makeDebugModel() throws -> AppModel {
        let configuration = AppLaunchConfiguration.current()
        let externalLinks = configuration.externalLinksOverride
            ?? AppExternalLinks(infoDictionary: Bundle.main.infoDictionary ?? [:])
        let container = try configuration.usesEphemeralStore
            ? ModelContainerFactory.makeInMemory()
            : ModelContainerFactory.makePersistent()
        let store = SwiftDataLaundryStore(modelContainer: container)
        let notificationClient: any NotificationClient = configuration.usesEphemeralStore
            ? UITestingNotificationClient(initialStatus: configuration.testingNotificationStatus)
            : UNUserNotificationCenterClient()
        let engine = LaundryEngine(
            store: store,
            notificationClient: notificationClient
        )
        let settingsStore: any SettingsStore
        if configuration.usesEphemeralStore {
            let suiteName = "com.laundrypets.ui-tests.\(UUID().uuidString)"
            guard let defaults = UserDefaults(suiteName: suiteName) else {
                throw SettingsStoreError.unavailableSuite(suiteName)
            }
            let baseStore = UserDefaultsSettingsStore(defaults: defaults)
            settingsStore = configuration.seedsCorruptSettings
                ? UITestingCorruptSettingsStore(base: baseStore)
                : baseStore
        } else {
            settingsStore = UserDefaultsSettingsStore(defaults: .standard)
        }
        return AppModel(
            engine: engine,
            settingsStore: settingsStore,
            haptics: configuration.disablesHaptics
                ? NoopHapticsClient()
                : LiveHapticsClient(),
            externalLinks: externalLinks,
            initialTab: configuration.initialTab.map { tab in
                switch tab {
                case .home:
                    .home
                case .history:
                    .history
                case .settings:
                    .settings
                }
            },
            seedScenario: configuration.seedScenario
        )
    }
    #endif

    private static func makeReleaseModel() throws -> AppModel {
        let externalLinks = AppExternalLinks(
            infoDictionary: Bundle.main.infoDictionary ?? [:]
        )
        let container = try ModelContainerFactory.makePersistent()
        let store = SwiftDataLaundryStore(modelContainer: container)
        let engine = LaundryEngine(
            store: store,
            notificationClient: UNUserNotificationCenterClient()
        )
        return AppModel(
            engine: engine,
            settingsStore: UserDefaultsSettingsStore(defaults: .standard),
            haptics: LiveHapticsClient(),
            externalLinks: externalLinks
        )
    }
}
