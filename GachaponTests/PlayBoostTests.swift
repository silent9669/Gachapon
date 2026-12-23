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

    @Test func appsOverTheGameCloseWhilePlayingAndComeBack() async throws {
        let store = try defaults(), overlays = FakeOverlays()
        let boost = PlayBoost(defaults: store, shortcuts: RecordingShortcuts(), overlays: overlays)
        await boost.gameStarted("zzz"); await boost.gameEnded("zzz")
        #expect(overlays.closed.isEmpty && overlays.opened.isEmpty)
        boost.settings.closeOverlays = true
        await boost.gameStarted("zzz")
        #expect(overlays.closed == ["Notch"])
        boost.reopenOverlays()
        #expect(overlays.opened.isEmpty)
        // Gachapon quit during the game: the next start opens them once.
        let next = PlayBoost(defaults: store, shortcuts: RecordingShortcuts(), overlays: overlays)
        next.reopenOverlays(); next.reopenOverlays()
        #expect(overlays.opened == [URL(fileURLWithPath: "/Applications/Notch.app")])
    }
}

@MainActor private final class FakeOverlays: OverlayControlling {
    var closed: [String] = [], opened: [URL] = []
    func running() -> [OverlayApp] { [OverlayApp(name: "Notch", url: URL(fileURLWithPath: "/Applications/Notch.app"))] }
    func quit(_ apps: [OverlayApp]) { closed += apps.map(\.name) }
    func open(_ urls: [URL]) { opened += urls }
}
