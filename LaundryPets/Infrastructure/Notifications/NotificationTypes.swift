import CryptoKit
import Foundation

nonisolated enum NotificationAuthorizationStatus: String, Codable, Sendable {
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

nonisolated struct NotificationAuthorizationSnapshot: Codable, Equatable, Sendable {
    var status: NotificationAuthorizationStatus
    var alertsEnabled: Bool
    var soundsEnabled: Bool
    var badgesEnabled: Bool

    static let notDetermined = NotificationAuthorizationSnapshot(
        status: .notDetermined,
        alertsEnabled: false,
        soundsEnabled: false,
        badgesEnabled: false
    )

    static let authorized = NotificationAuthorizationSnapshot(
        status: .authorized,
        alertsEnabled: true,
        soundsEnabled: true,
        badgesEnabled: true
    )
}

nonisolated enum LaundryNotificationKind: String, Codable, CaseIterable, Sendable {
    case nextAction = "next_action"
    case dueReminder = "due_reminder"
}

/// A platform-independent notification response that the application layer can handle.
nonisolated enum NotificationResponseAction: String, Codable, Equatable, Sendable {
    case defaultOpen
    case openPet
    case completeStep
    case startCycle
}

nonisolated enum NotificationPayloadError: Error, Equatable {
    case missingValue(String)
    case invalidValue(String)
    case unsupportedVersion(Int)
}

nonisolated struct NotificationPayload: Codable, Equatable, Hashable, Sendable {
    static let currentVersion = 2

    let version: Int
    let kind: LaundryNotificationKind
    let petID: UUID
    let cycleID: UUID?
    let stepIndex: Int?
    let revision: Int?
    let dueStateToken: String?

    init(
        version: Int = NotificationPayload.currentVersion,
        kind: LaundryNotificationKind,
        petID: UUID,
        cycleID: UUID? = nil,
        stepIndex: Int? = nil,
        revision: Int? = nil,
        dueStateToken: String? = nil
    ) {
        self.version = version
        self.kind = kind
        self.petID = petID
        self.cycleID = cycleID
        self.stepIndex = stepIndex
        self.revision = revision
        self.dueStateToken = dueStateToken
    }

    init(userInfo: [AnyHashable: Any]) throws {
        func stringValue(for key: String) -> String? {
            if let value = userInfo[key] as? String {
                return value
            }
            if let value = userInfo[key] as? NSNumber {
                return value.stringValue
            }
            return nil
        }

        guard let versionString = stringValue(for: UserInfoKey.version),
              let version = Int(versionString) else {
            throw NotificationPayloadError.missingValue(UserInfoKey.version)
        }
        guard version == Self.currentVersion else {
            throw NotificationPayloadError.unsupportedVersion(version)
        }
        guard let kindString = stringValue(for: UserInfoKey.kind),
              let kind = LaundryNotificationKind(rawValue: kindString) else {
            throw NotificationPayloadError.invalidValue(UserInfoKey.kind)
        }
        guard let petIDString = stringValue(for: UserInfoKey.petID),
              let petID = UUID(uuidString: petIDString) else {
            throw NotificationPayloadError.invalidValue(UserInfoKey.petID)
        }

        let cycleID: UUID?
        if let cycleIDString = stringValue(for: UserInfoKey.cycleID) {
            guard let decodedCycleID = UUID(uuidString: cycleIDString) else {
                throw NotificationPayloadError.invalidValue(UserInfoKey.cycleID)
            }
            cycleID = decodedCycleID
        } else {
            cycleID = nil
        }

        let stepIndex: Int?
        if let stepIndexString = stringValue(for: UserInfoKey.stepIndex) {
            guard let decodedStepIndex = Int(stepIndexString) else {
                throw NotificationPayloadError.invalidValue(UserInfoKey.stepIndex)
            }
            stepIndex = decodedStepIndex
        } else {
            stepIndex = nil
        }

        let revision: Int?
        if let revisionString = stringValue(for: UserInfoKey.revision) {
            guard let decodedRevision = Int(revisionString) else {
                throw NotificationPayloadError.invalidValue(UserInfoKey.revision)
            }
            revision = decodedRevision
        } else {
            revision = nil
        }

        let dueStateToken = stringValue(for: UserInfoKey.dueStateToken)

        try Self.validate(
            kind: kind,
            cycleID: cycleID,
            stepIndex: stepIndex,
            revision: revision,
            dueStateToken: dueStateToken
        )

        self.init(
            version: version,
            kind: kind,
            petID: petID,
            cycleID: cycleID,
            stepIndex: stepIndex,
            revision: revision,
            dueStateToken: dueStateToken
        )
    }

    private static func validate(
        kind: LaundryNotificationKind,
        cycleID: UUID?,
        stepIndex: Int?,
        revision: Int?,
        dueStateToken: String?
    ) throws {
        switch kind {
        case .nextAction:
            guard cycleID != nil else {
                throw NotificationPayloadError.missingValue(UserInfoKey.cycleID)
            }
            guard let stepIndex else {
                throw NotificationPayloadError.missingValue(UserInfoKey.stepIndex)
            }
            guard stepIndex >= 0 else {
                throw NotificationPayloadError.invalidValue(UserInfoKey.stepIndex)
            }
            guard let revision else {
                throw NotificationPayloadError.missingValue(UserInfoKey.revision)
            }
            guard revision > 0 else {
                throw NotificationPayloadError.invalidValue(UserInfoKey.revision)
            }
        case .dueReminder:
            guard let dueStateToken else {
                throw NotificationPayloadError.missingValue(UserInfoKey.dueStateToken)
            }
            guard !dueStateToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw NotificationPayloadError.invalidValue(UserInfoKey.dueStateToken)
            }
        }
    }

    var userInfo: [String: String] {
        var values = [
            UserInfoKey.version: String(version),
            UserInfoKey.kind: kind.rawValue,
            UserInfoKey.petID: petID.uuidString.lowercased()
        ]
        if let cycleID {
            values[UserInfoKey.cycleID] = cycleID.uuidString.lowercased()
        }
        if let stepIndex {
            values[UserInfoKey.stepIndex] = String(stepIndex)
        }
        if let revision {
            values[UserInfoKey.revision] = String(revision)
        }
        if let dueStateToken {
            values[UserInfoKey.dueStateToken] = dueStateToken
        }
        return values
    }

    enum UserInfoKey {
        static let version = "lp_payload_version"
        static let kind = "lp_kind"
        static let petID = "lp_pet_id"
        static let cycleID = "lp_cycle_id"
        static let stepIndex = "lp_step_index"
        static let revision = "lp_revision"
        static let dueStateToken = "lp_due_state_token"
    }
}

/// Describes every persisted fact that determines whether a due reminder is current.
nonisolated struct DueReminderStateFacts: Equatable, Sendable {
    let petID: UUID
    let routineStateToken: String
    let careAnchorDate: Date
    let lastCompletedAt: Date?
    let completedCycleCount: Int
    let nextDueDate: Date
}

nonisolated enum DueReminderStateToken {
    /// Creates a stable opaque token from a losslessly encoded state description.
    static func make(facts: DueReminderStateFacts) -> String {
        let components = [
            facts.petID.uuidString.lowercased(),
            facts.routineStateToken,
            dateComponent(facts.careAnchorDate),
            facts.lastCompletedAt.map(dateComponent) ?? "none",
            String(facts.completedCycleCount),
            dateComponent(facts.nextDueDate)
        ]
        let canonicalState = components
            .map { "\($0.utf8.count):\($0)" }
            .joined(separator: "|")
        let digest = SHA256.hash(data: Data(canonicalState.utf8))
        return "due-v1-" + digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func dateComponent(_ date: Date) -> String {
        String(date.timeIntervalSinceReferenceDate.bitPattern, radix: 16)
    }
}

nonisolated enum NotificationCategoryIdentifier: String, Codable, Sendable {
    case nextAction = "LAUNDRY_PETS_NEXT_ACTION_V1"
    case dueReminder = "LAUNDRY_PETS_DUE_REMINDER_V1"
}

nonisolated enum NotificationActionIdentifier: String, Codable, Sendable {
    case openPet = "LAUNDRY_PETS_OPEN_PET_V1"
    case completeStep = "LAUNDRY_PETS_COMPLETE_STEP_V1"
    case startCycle = "LAUNDRY_PETS_START_CYCLE_V1"
}

nonisolated enum LaundryNotificationIdentifier {
    static let appOwnedPrefix = "lp."

    static func nextAction(cycleID: UUID, stepIndex: Int) -> String {
        "\(appOwnedPrefix)cycle.\(component(cycleID)).step.\(stepIndex).deadline"
    }

    static func dueReminder(petID: UUID) -> String {
        "\(appOwnedPrefix)pet.\(component(petID)).due"
    }

    static func isAppOwned(_ identifier: String) -> Bool {
        identifier.hasPrefix(appOwnedPrefix)
    }

    private static func component(_ id: UUID) -> String {
        id.uuidString.lowercased()
    }
}

nonisolated struct ScheduledNotification: Codable, Equatable, Hashable, Sendable {
    let identifier: String
    let fireDate: Date
    let title: String
    let body: String
    let categoryIdentifier: NotificationCategoryIdentifier
    let includesSound: Bool
    let payload: NotificationPayload

    var signature: String {
        let envelope = SignatureEnvelope(
            fireDate: fireDate,
            title: title,
            body: body,
            categoryIdentifier: categoryIdentifier,
            includesSound: includesSound,
            payload: payload
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(envelope) else {
            assertionFailure("ScheduledNotification contains only JSON-encodable values")
            return ""
        }
        return data.base64EncodedString()
    }

    static let signatureUserInfoKey = "lp_plan_signature"

    private struct SignatureEnvelope: Codable {
        let fireDate: Date
        let title: String
        let body: String
        let categoryIdentifier: NotificationCategoryIdentifier
        let includesSound: Bool
        let payload: NotificationPayload
    }
}

nonisolated struct PendingNotificationRequest: Equatable, Sendable {
    let identifier: String
    let signature: String?

    var isAppOwned: Bool {
        LaundryNotificationIdentifier.isAppOwned(identifier)
    }
}

nonisolated struct DeliveredNotificationRequest: Equatable, Sendable {
    let identifier: String
    let payload: NotificationPayload?
}

nonisolated struct NotificationPlan: Equatable, Sendable {
    let notifications: [ScheduledNotification]

    init(notifications: [ScheduledNotification]) {
        let grouped = Dictionary(grouping: notifications, by: \.identifier)
        self.notifications = grouped.compactMap { _, candidates in
            candidates.max { $0.signature < $1.signature }
        }
        .sorted { $0.identifier < $1.identifier }
    }

    static let empty = NotificationPlan(notifications: [])
}
