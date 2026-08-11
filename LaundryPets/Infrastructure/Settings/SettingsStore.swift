import Foundation

nonisolated protocol SettingsStore: Sendable {
    func load() async throws -> AppPreferences
    func save(_ preferences: AppPreferences) async throws
    func reset() async
}

nonisolated final class UserDefaultsSettingsStore: SettingsStore, @unchecked Sendable {
    static let defaultKey = "com.laundrypets.app-preferences"
    static let defaultQuarantineKey = "\(defaultKey).quarantine"

    private let defaults: UserDefaults
    private let key: String
    private let lock = NSLock()

    init(
        defaults: UserDefaults,
        key: String = UserDefaultsSettingsStore.defaultKey
    ) {
        self.defaults = defaults
        self.key = key
    }

    init(
        suiteName: String,
        key: String = UserDefaultsSettingsStore.defaultKey
    ) throws {
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            throw SettingsStoreError.unavailableSuite(suiteName)
        }
        self.defaults = defaults
        self.key = key
    }

    func load() async throws -> AppPreferences {
        try withLock {
            guard let data = defaults.data(forKey: key) else {
                return .defaults
            }

            do {
                let schema = try JSONDecoder().decode(StoredSchema.self, from: data)
                if let version = schema.schemaVersion,
                   version > AppPreferences.currentSchemaVersion {
                    quarantine(data)
                    throw SettingsStoreError.unsupportedSchemaVersion(version)
                }

                let preferences = try JSONDecoder().decode(AppPreferences.self, from: data)
                let canonicalData = try Self.makeEncoder().encode(preferences)
                if canonicalData != data {
                    defaults.set(canonicalData, forKey: key)
                }
                return preferences
            } catch let error as SettingsStoreError {
                throw error
            } catch {
                quarantine(data)
                throw SettingsStoreError.corruptPreferences
            }
        }
    }

    func save(_ preferences: AppPreferences) async throws {
        try withLock {
            let data = try Self.makeEncoder().encode(preferences)
            defaults.set(data, forKey: key)
        }
    }

    func reset() async {
        withLock {
            defaults.removeObject(forKey: key)
            defaults.removeObject(forKey: quarantineKey)
        }
    }

    private var quarantineKey: String {
        "\(key).quarantine"
    }

    private func quarantine(_ data: Data) {
        defaults.set(data, forKey: quarantineKey)
    }

    private func withLock<Result>(_ operation: () throws -> Result) rethrows -> Result {
        lock.lock()
        defer { lock.unlock() }
        return try operation()
    }

    private static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    private struct StoredSchema: Decodable {
        let schemaVersion: Int?
    }
}

nonisolated enum SettingsStoreError: Error, Equatable, LocalizedError {
    case unavailableSuite(String)
    case corruptPreferences
    case unsupportedSchemaVersion(Int)

    var errorDescription: String? {
        switch self {
        case let .unavailableSuite(suiteName):
            String(localized: "The settings store \(suiteName) is unavailable.")
        case .corruptPreferences:
            String(localized: "Saved settings could not be read. The original data was preserved.")
        case .unsupportedSchemaVersion:
            String(localized: "Saved settings were created by a newer version of Laundry Pets. Update the app to continue.")
        }
    }
}
