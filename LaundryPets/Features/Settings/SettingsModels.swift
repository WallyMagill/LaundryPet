import Foundation

enum NotificationPermissionPresentation: Equatable, Sendable {
    case notDetermined
    case denied
    case authorized
    case provisional
    case ephemeral
    case unavailable

    var canSchedule: Bool {
        switch self {
        case .authorized, .provisional, .ephemeral:
            true
        case .notDetermined, .denied, .unavailable:
            false
        }
    }

    var statusText: String {
        switch self {
        case .notDetermined:
            String(localized: "Not requested")
        case .denied:
            String(localized: "Off in iPhone Settings")
        case .authorized:
            String(localized: "Allowed")
        case .provisional:
            String(localized: "Delivered quietly")
        case .ephemeral:
            String(localized: "Allowed for this session")
        case .unavailable:
            String(localized: "Unavailable")
        }
    }
}

enum SettingsAppearance: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    var id: Self { self }

    var title: String {
        switch self {
        case .system:
            String(localized: "Automatic")
        case .light:
            String(localized: "Light")
        case .dark:
            String(localized: "Dark")
        }
    }
}

struct SettingsPresentation: Equatable, Sendable {
    let notificationsEnabled: Bool
    let notificationSoundsEnabled: Bool
    let hapticsEnabled: Bool
    let stageCompletionRemindersEnabled: Bool
    let careDueRemindersEnabled: Bool
    let appearance: SettingsAppearance
    let notificationPermission: NotificationPermissionPresentation
    let appVersion: String
    let buildNumber: String
    let privacyPolicyURL: URL?
    let supportURL: URL?
}

enum SettingsControl: Hashable, Sendable {
    case notifications
    case notificationSounds
    case haptics
    case stageCompletionReminders
    case careDueReminders
    case appearance
    case reset
    case deleteAllData
}

enum SettingsChange: Hashable, Sendable {
    case notificationsEnabled(Bool)
    case notificationSoundsEnabled(Bool)
    case hapticsEnabled(Bool)
    case stageCompletionRemindersEnabled(Bool)
    case careDueRemindersEnabled(Bool)
    case appearance(SettingsAppearance)

    var control: SettingsControl {
        switch self {
        case .notificationsEnabled:
            .notifications
        case .notificationSoundsEnabled:
            .notificationSounds
        case .hapticsEnabled:
            .haptics
        case .stageCompletionRemindersEnabled:
            .stageCompletionReminders
        case .careDueRemindersEnabled:
            .careDueReminders
        case .appearance:
            .appearance
        }
    }
}
