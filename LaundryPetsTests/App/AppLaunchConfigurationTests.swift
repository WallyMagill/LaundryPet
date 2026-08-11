import Foundation
import Testing
@testable import LaundryPets

#if DEBUG
@Suite("App launch configuration")
struct AppLaunchConfigurationTests {
    @Test("Debug UI-test arguments activate only deterministic test dependencies")
    func uiTestingArgumentsAreScoped() throws {
        let privacyURL = "https://privacy.example.invalid/laundry-pets"
        let supportURL = "https://support.example.invalid/laundry-pets"
        let configuration = AppLaunchConfiguration.current(arguments: [
            "LaundryPets",
            "-ui-testing",
            "-disable-animations",
            "-seed-scenario",
            "settled",
            "-initial-tab",
            "settings",
            "-notification-status",
            "denied",
            "-seed-corrupt-settings",
            "YES",
            "-privacy-policy-url",
            privacyURL,
            "-support-url",
            supportURL
        ])

        #expect(configuration.usesEphemeralStore)
        #expect(configuration.disablesHaptics)
        #expect(configuration.seedScenario == .settled)
        #expect(configuration.initialTab == .settings)
        #expect(configuration.testingNotificationStatus == .denied)
        #expect(configuration.seedsCorruptSettings)
        #expect(
            configuration.externalLinksOverride?.privacyPolicyURL
                == URL(string: privacyURL)
        )
        #expect(
            configuration.externalLinksOverride?.supportURL
                == URL(string: supportURL)
        )
    }

    @Test("External-link arguments are ignored outside UI testing")
    func externalLinkArgumentsRequireUITesting() {
        let configuration = AppLaunchConfiguration.current(arguments: [
            "LaundryPets",
            "-privacy-policy-url",
            "https://privacy.example.invalid/laundry-pets",
            "-support-url",
            "https://support.example.invalid/laundry-pets"
        ])

        #expect(!configuration.usesEphemeralStore)
        #expect(!configuration.disablesHaptics)
        #expect(configuration.externalLinksOverride == nil)
        #expect(configuration.testingNotificationStatus == .notDetermined)
        #expect(!configuration.seedsCorruptSettings)
    }
}
#endif
