import Foundation

enum OnboardingNotificationPermission: Equatable, Sendable {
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
}
struct OnboardingDraft: Equatable, Sendable {
    var pet: PetEditorDraft
    var wantsNotifications: Bool

    init(
        pet: PetEditorDraft = PetEditorDraft(),
        wantsNotifications: Bool = false
    ) {
        self.pet = pet
        self.wantsNotifications = wantsNotifications
    }
}
