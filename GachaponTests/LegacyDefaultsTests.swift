// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
@testable import Gachapon

@Suite struct LegacyDefaultsTests {
    @Test func copiesMissingKeysOnceAndKeepsNewValues() throws {
        let name = "gachapon.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("kept", forKey: "appTheme")
        LegacyDefaults.migrate(into: defaults, legacy: ["appTheme": "old", "playSessions": Data([1]), "NSWindow Frame x": "y"])
        #expect(defaults.string(forKey: "appTheme") == "kept")
        #expect(defaults.data(forKey: "playSessions") == Data([1]))
        #expect(defaults.object(forKey: "NSWindow Frame x") == nil)
        LegacyDefaults.migrate(into: defaults, legacy: ["region": "cn"])
        #expect(defaults.object(forKey: "region") == nil)
    }
}
