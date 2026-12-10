// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation

/// The app's bundle ID changed with the rename; copy play history and settings once.
enum LegacyDefaults {
    static let legacyDomain = "com.lo7ted.macgacha"
    static let migratedKey = "legacyDefaultsMigrated"

    static func migrate(into defaults: UserDefaults = .standard, legacy: [String: Any]? = UserDefaults.standard.persistentDomain(forName: legacyDomain)) {
        guard !defaults.bool(forKey: migratedKey) else { return }
        for (key, value) in legacy ?? [:] where defaults.object(forKey: key) == nil && !key.hasPrefix("NS") && !key.hasPrefix("Apple") {
            defaults.set(value, forKey: key)
        }
        defaults.set(true, forKey: migratedKey)
    }
}
