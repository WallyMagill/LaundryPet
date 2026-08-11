import Foundation
import Testing
@testable import LaundryPets

struct AppPreferencesTests {
    @Test("Fresh stores return one canonical default value")
    func defaults() async throws {
        let suite = uniqueSuiteName()
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = try UserDefaultsSettingsStore(suiteName: suite)

        let preferences = try await store.load()

        #expect(preferences == .defaults)
        #expect(preferences.schemaVersion == AppPreferences.currentSchemaVersion)
        #expect(defaults.data(forKey: UserDefaultsSettingsStore.defaultKey) == nil)
        #expect(defaults.data(forKey: UserDefaultsSettingsStore.defaultQuarantineKey) == nil)
    }

    @Test("Preferences persist as one JSON value in an isolated suite")
    func JSONRoundTrip() async throws {
        let suite = uniqueSuiteName()
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = try UserDefaultsSettingsStore(suiteName: suite)
        let expected = AppPreferences(
            notificationsEnabled: false,
            notificationSoundsEnabled: false,
            hapticsEnabled: false,
            appearance: .dark,
            hasCompletedOnboarding: true,
            stageCompletionRemindersEnabled: false,
            careDueRemindersEnabled: true
        )

        try await store.save(expected)
        let reloaded = try await store.load()

        #expect(reloaded == expected)
        #expect(defaults.data(forKey: UserDefaultsSettingsStore.defaultKey) != nil)
    }

    @Test("Older partial JSON migrates missing flags to current defaults")
    func migratesVersionZeroJSON() async throws {
        let suite = uniqueSuiteName()
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(
            Data(#"{"notificationsEnabled":false,"appearance":"light"}"#.utf8),
            forKey: UserDefaultsSettingsStore.defaultKey
        )
        let store = try UserDefaultsSettingsStore(suiteName: suite)

        let migrated = try await store.load()
        let migratedData = try #require(
            defaults.data(forKey: UserDefaultsSettingsStore.defaultKey)
        )
        let persistedMigration = try #require(
            JSONSerialization.jsonObject(with: migratedData) as? [String: Any]
        )

        #expect(migrated.schemaVersion == AppPreferences.currentSchemaVersion)
        #expect(
            persistedMigration["schemaVersion"] as? Int
                == AppPreferences.currentSchemaVersion
        )
        #expect(migrated.notificationsEnabled == false)
        #expect(migrated.appearance == .light)
        #expect(migrated.notificationSoundsEnabled == AppPreferences.defaults.notificationSoundsEnabled)
        #expect(migrated.hapticsEnabled == AppPreferences.defaults.hapticsEnabled)
        #expect(
            migrated.stageCompletionRemindersEnabled
                == AppPreferences.defaults.stageCompletionRemindersEnabled
        )
    }

    @Test("Corrupt persisted JSON is quarantined without overwriting the original")
    func corruptionIsQuarantined() async throws {
        let suite = uniqueSuiteName()
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let corruptData = Data("not-json".utf8)
        defaults.set(corruptData, forKey: UserDefaultsSettingsStore.defaultKey)
        let store = try UserDefaultsSettingsStore(suiteName: suite)

        await #expect(throws: SettingsStoreError.corruptPreferences) {
            _ = try await store.load()
        }

        #expect(defaults.data(forKey: UserDefaultsSettingsStore.defaultKey) == corruptData)
        #expect(defaults.data(forKey: UserDefaultsSettingsStore.defaultQuarantineKey) == corruptData)
    }

    @Test("Incomplete current-schema JSON is corrupt rather than default-filled")
    func incompleteCurrentSchemaIsQuarantined() async throws {
        let suite = uniqueSuiteName()
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let incompleteData = Data(
            #"{"schemaVersion":1,"notificationsEnabled":false}"#.utf8
        )
        defaults.set(incompleteData, forKey: UserDefaultsSettingsStore.defaultKey)
        let store = try UserDefaultsSettingsStore(suiteName: suite)

        await #expect(throws: SettingsStoreError.corruptPreferences) {
            _ = try await store.load()
        }

        #expect(defaults.data(forKey: UserDefaultsSettingsStore.defaultKey) == incompleteData)
        #expect(
            defaults.data(forKey: UserDefaultsSettingsStore.defaultQuarantineKey)
                == incompleteData
        )
    }

    @Test("Preferences from a future schema are quarantined and never downgraded")
    func futureSchemaIsQuarantined() async throws {
        let suite = uniqueSuiteName()
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let futureVersion = AppPreferences.currentSchemaVersion + 1
        let futureData = Data(
            #"{"schemaVersion":\#(futureVersion),"notificationsEnabled":false}"#.utf8
        )
        defaults.set(futureData, forKey: UserDefaultsSettingsStore.defaultKey)
        let store = try UserDefaultsSettingsStore(suiteName: suite)

        await #expect(
            throws: SettingsStoreError.unsupportedSchemaVersion(futureVersion)
        ) {
            _ = try await store.load()
        }

        #expect(defaults.data(forKey: UserDefaultsSettingsStore.defaultKey) == futureData)
        #expect(defaults.data(forKey: UserDefaultsSettingsStore.defaultQuarantineKey) == futureData)
    }

    @Test("Different suites never leak preferences into each other")
    func isolatedSuites() async throws {
        let firstSuite = uniqueSuiteName()
        let secondSuite = uniqueSuiteName()
        let firstDefaults = try #require(UserDefaults(suiteName: firstSuite))
        let secondDefaults = try #require(UserDefaults(suiteName: secondSuite))
        firstDefaults.removePersistentDomain(forName: firstSuite)
        secondDefaults.removePersistentDomain(forName: secondSuite)
        defer {
            firstDefaults.removePersistentDomain(forName: firstSuite)
            secondDefaults.removePersistentDomain(forName: secondSuite)
        }
        let firstStore = try UserDefaultsSettingsStore(suiteName: firstSuite)
        let secondStore = try UserDefaultsSettingsStore(suiteName: secondSuite)
        var firstPreferences = AppPreferences.defaults
        firstPreferences.appearance = .dark
        firstPreferences.hasCompletedOnboarding = true

        try await firstStore.save(firstPreferences)

        #expect(try await firstStore.load() == firstPreferences)
        #expect(try await secondStore.load() == .defaults)
    }

    private func uniqueSuiteName() -> String {
        "LaundryPetsTests.\(UUID().uuidString)"
    }
}
