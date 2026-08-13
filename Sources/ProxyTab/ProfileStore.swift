import Foundation

final class ProfileStore {
    private let defaults: UserDefaults
    private let legacyDefaults = UserDefaults(suiteName: "dev.proxytab.app")
    private let profilesKey = "proxyProfiles.v1"
    private let serviceKey = "selectedNetworkService.v1"
    private let profileKey = "selectedProfileID.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        migrateLegacySettingsIfNeeded()
    }

    private func migrateLegacySettingsIfNeeded() {
        guard defaults.data(forKey: profilesKey) == nil,
              let legacyDefaults,
              let data = legacyDefaults.data(forKey: profilesKey) else { return }

        defaults.set(data, forKey: profilesKey)
        defaults.set(legacyDefaults.string(forKey: serviceKey), forKey: serviceKey)
        defaults.set(legacyDefaults.string(forKey: profileKey), forKey: profileKey)
    }

    func loadProfiles() -> [ProxyProfile] {
        guard let data = defaults.data(forKey: profilesKey),
              let profiles = try? JSONDecoder().decode([ProxyProfile].self, from: data),
              !profiles.isEmpty else {
            return [ProxyProfile()]
        }
        return profiles
    }

    func saveProfiles(_ profiles: [ProxyProfile]) {
        guard let data = try? JSONEncoder().encode(profiles) else { return }
        defaults.set(data, forKey: profilesKey)
    }

    var selectedService: String? {
        get { defaults.string(forKey: serviceKey) }
        set { defaults.set(newValue, forKey: serviceKey) }
    }

    var selectedProfileID: UUID? {
        get { defaults.string(forKey: profileKey).flatMap(UUID.init(uuidString:)) }
        set { defaults.set(newValue?.uuidString, forKey: profileKey) }
    }
}
