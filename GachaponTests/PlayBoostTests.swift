// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Synchronization
import Testing
@testable import Gachapon

private final class RecordingShortcuts: ShortcutRunning {
    let runs = Mutex<[String]>([])
    func list() async -> [String] { ["Game Focus", "Work"] }
    func run(_ name: String) async { runs.withLock { $0.append(name) } }
}

@Suite @MainActor struct PlayBoostTests {
    private func defaults() throws -> UserDefaults {
        let name = "gachapon.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func firstStartAndLastEndRunShortcutsAndHoldActivity() async throws {
        let shortcuts = RecordingShortcuts(), boost = PlayBoost(defaults: try defaults(), shortcuts: shortcuts)
        boost.settings.startShortcut = "Game Focus"; boost.settings.endShortcut = "Work"
        await boost.gameStarted("genshin")
        #expect(boost.isKeepingAwake)
        await boost.gameStarted("zzz")
        await boost.gameEnded("genshin")
        #expect(boost.isKeepingAwake)
        await boost.gameEnded("zzz")
        await boost.gameEnded("zzz")
        #expect(!boost.isKeepingAwake)
        #expect(shortcuts.runs.withLock { $0 } == ["Game Focus", "Work"])
        await boost.refreshShortcuts()
        #expect(boost.availableShortcuts == ["Game Focus", "Work"])
    }

    @Test func settingsPersistAndKeepAwakeCanBeOff() async throws {
        let store = try defaults()
        let boost = PlayBoost(defaults: store, shortcuts: RecordingShortcuts())
        boost.settings.keepAwake = false; boost.settings.hideOtherApps = false
        #expect(PlayBoost(defaults: store, shortcuts: RecordingShortcuts()).settings == boost.settings)
        await boost.gameStarted("genshin")
        #expect(!boost.isKeepingAwake)
    }
}
