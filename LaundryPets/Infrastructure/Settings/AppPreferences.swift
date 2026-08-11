import Foundation

nonisolated enum AppAppearancePreference: String, Codable, CaseIterable, Sendable {
    case system
    case light
    case dark
}

nonisolated struct AppPreferences: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 1

    let schemaVersion: Int
    var notificationsEnabled: Bool
    var notificationSoundsEnabled: Bool
    var hapticsEnabled: Bool
    var appearance: AppAppearancePreference
    var hasCompletedOnboarding: Bool
    var stageCompletionRemindersEnabled: Bool
    var careDueRemindersEnabled: Bool

    init(
        notificationsEnabled: Bool = true,
        notificationSoundsEnabled: Bool = true,
        hapticsEnabled: Bool = true,
        appearance: AppAppearancePreference = .system,
        hasCompletedOnboarding: Bool = false,
        stageCompletionRemindersEnabled: Bool = true,
        careDueRemindersEnabled: Bool = true
    ) {
        schemaVersion = Self.currentSchemaVersion
        self.notificationsEnabled = notificationsEnabled
        self.notificationSoundsEnabled = notificationSoundsEnabled
        self.hapticsEnabled = hapticsEnabled
        self.appearance = appearance
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.stageCompletionRemindersEnabled = stageCompletionRemindersEnabled
        self.careDueRemindersEnabled = careDueRemindersEnabled
    }

    static let defaults = AppPreferences()

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case notificationsEnabled
        case notificationSoundsEnabled
        case hapticsEnabled
        case appearance
        case hasCompletedOnboarding
        case stageCompletionRemindersEnabled
        case careDueRemindersEnabled
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let storedVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 0
        guard storedVersion <= Self.currentSchemaVersion else {
            throw AppPreferencesCodingError.unsupportedSchemaVersion(storedVersion)
        }

        schemaVersion = Self.currentSchemaVersion
        if storedVersion == 0 {
            notificationsEnabled = try container.decodeIfPresent(
                Bool.self,
                forKey: .notificationsEnabled
            ) ?? Self.defaults.notificationsEnabled
            notificationSoundsEnabled = try container.decodeIfPresent(
                Bool.self,
                forKey: .notificationSoundsEnabled
            ) ?? Self.defaults.notificationSoundsEnabled
            hapticsEnabled = try container.decodeIfPresent(
                Bool.self,
                forKey: .hapticsEnabled
            ) ?? Self.defaults.hapticsEnabled
            appearance = try container.decodeIfPresent(
                AppAppearancePreference.self,
                forKey: .appearance
            ) ?? Self.defaults.appearance
            hasCompletedOnboarding = try container.decodeIfPresent(
                Bool.self,
                forKey: .hasCompletedOnboarding
            ) ?? Self.defaults.hasCompletedOnboarding
            stageCompletionRemindersEnabled = try container.decodeIfPresent(
                Bool.self,
                forKey: .stageCompletionRemindersEnabled
            ) ?? Self.defaults.stageCompletionRemindersEnabled
            careDueRemindersEnabled = try container.decodeIfPresent(
                Bool.self,
                forKey: .careDueRemindersEnabled
            ) ?? Self.defaults.careDueRemindersEnabled
        } else {
            notificationsEnabled = try container.decode(
                Bool.self,
                forKey: .notificationsEnabled
            )
            notificationSoundsEnabled = try container.decode(
                Bool.self,
                forKey: .notificationSoundsEnabled
            )
            hapticsEnabled = try container.decode(
                Bool.self,
                forKey: .hapticsEnabled
            )
            appearance = try container.decode(
                AppAppearancePreference.self,
                forKey: .appearance
            )
            hasCompletedOnboarding = try container.decode(
                Bool.self,
                forKey: .hasCompletedOnboarding
            )
            stageCompletionRemindersEnabled = try container.decode(
                Bool.self,
                forKey: .stageCompletionRemindersEnabled
            )
            careDueRemindersEnabled = try container.decode(
                Bool.self,
                forKey: .careDueRemindersEnabled
            )
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(Self.currentSchemaVersion, forKey: .schemaVersion)
        try container.encode(notificationsEnabled, forKey: .notificationsEnabled)
        try container.encode(notificationSoundsEnabled, forKey: .notificationSoundsEnabled)
        try container.encode(hapticsEnabled, forKey: .hapticsEnabled)
        try container.encode(appearance, forKey: .appearance)
        try container.encode(hasCompletedOnboarding, forKey: .hasCompletedOnboarding)
        try container.encode(
            stageCompletionRemindersEnabled,
            forKey: .stageCompletionRemindersEnabled
        )
        try container.encode(careDueRemindersEnabled, forKey: .careDueRemindersEnabled)
    }
}

nonisolated enum AppPreferencesCodingError: Error, Equatable {
    case unsupportedSchemaVersion(Int)
}
