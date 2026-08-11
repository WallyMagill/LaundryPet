#if DEBUG
import Foundation

/// A deterministic UI-automation seam for the launch recovery screen. Unit
/// tests separately prove that the live store quarantines corrupt bytes.
actor UITestingCorruptSettingsStore: SettingsStore {
    private let base: any SettingsStore
    private var shouldFailLoad = true

    init(base: any SettingsStore) {
        self.base = base
    }

    func load() async throws -> AppPreferences {
        if shouldFailLoad {
            throw SettingsStoreError.corruptPreferences
        }
        return try await base.load()
    }

    func save(_ preferences: AppPreferences) async throws {
        try await base.save(preferences)
    }

    func reset() async {
        shouldFailLoad = false
        await base.reset()
    }
}
#endif
