// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import SwiftUI
import Testing
@testable import Gachapon

@Suite @MainActor struct PlayBoostTests {
    private func defaults() throws -> UserDefaults {
        let name = "gachapon.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func firstStartAndLastEndHoldActivity() async throws {
        let boost = PlayBoost(defaults: try defaults())
        boost.gameStarted("genshin")
        #expect(boost.isKeepingAwake)
        boost.gameStarted("zzz")
        boost.gameEnded("genshin")
        #expect(boost.isKeepingAwake)
        boost.gameEnded("zzz")
        boost.gameEnded("zzz")
        #expect(!boost.isKeepingAwake)
    }

    @Test func settingsPersistAndKeepAwakeCanBeOff() async throws {
        let store = try defaults()
        let boost = PlayBoost(defaults: store)
        boost.settings.keepAwake = false; boost.settings.hideOtherApps = false
        #expect(PlayBoost(defaults: store).settings == boost.settings)
        boost.gameStarted("genshin")
        #expect(!boost.isKeepingAwake)
    }

    @Test func appsOverTheGameCloseWhilePlayingAndComeBack() async throws {
        let store = try defaults(), overlays = FakeOverlays()
        let boost = PlayBoost(defaults: store, overlays: overlays)
        boost.gameStarted("zzz"); boost.gameEnded("zzz")
        #expect(overlays.closed.isEmpty && overlays.opened.isEmpty)
        boost.settings.closeOverlays = true
        boost.gameStarted("zzz")
        #expect(overlays.closed == ["Notch"])
        boost.reopenOverlays()
        #expect(overlays.opened.isEmpty)
        // Gachapon quit during the game: the next start opens them once.
        let next = PlayBoost(defaults: store, overlays: overlays)
        next.reopenOverlays(); next.reopenOverlays()
        #expect(overlays.opened == [URL(fileURLWithPath: "/Applications/Notch.app")])
    }

    @Test func pickedAppsQuitOnceAndUtilitiesThatOpenLaterCloseWithTheWindow() async throws {
        let overlays = FakeOverlays(), boost = PlayBoost(defaults: try defaults(), overlays: overlays)
        boost.settings.quitApps = ["/Applications/Browser.app", "/Applications/Gone.app"]
        #expect(boost.openApps().map(\.name).contains("Browser") && boost.openApps().count == 3)
        boost.gameStarted("zzz")
        #expect(overlays.closed == ["Browser"])
        boost.gameWindowOpened()
        #expect(overlays.closed == ["Browser"])
        boost.settings.closeOverlays = true
        boost.gameWindowOpened()
        #expect(overlays.closed == ["Browser", "Notch"])
        boost.gameEnded("zzz")
        #expect(Set(overlays.opened.map(\.lastPathComponent)) == ["Browser.app", "Notch.app"])
        boost.gameWindowOpened()
        #expect(overlays.closed.count == 2)
    }

    /// The list once stayed empty: it was loaded in the view behind the popover.
    @Test func theQuitAppsListLoadsTheOpenAppsItself() async throws {
        let overlays = FakeOverlays(), boost = PlayBoost(defaults: try defaults(), overlays: overlays)
        func height() -> CGFloat {
            let host = NSHostingView(rootView: QuitAppsList(boost: boost).frame(width: 240))
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 400), styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
            defer { window.close() }
            host.layoutSubtreeIfNeeded()
            return host.fittingSize.height
        }
        // Rows are at least 34 points high: two apps, then the line that says there are none.
        #expect(height() >= 68)
        overlays.regular = []
        #expect((34..<68).contains(height()))
    }

    @Test func closedAppsStayClosedWhenThePlayerWantsThat() async throws {
        let overlays = FakeOverlays(), boost = PlayBoost(defaults: try defaults(), overlays: overlays)
        boost.settings.closeOverlays = true; boost.settings.reopenApps = false
        boost.gameStarted("zzz"); boost.gameEnded("zzz")
        #expect(overlays.closed == ["Notch"] && overlays.opened.isEmpty)
    }

    /// The game was running when Gachapon opened: its start actions already ran, its end actions still have to.
    @Test func aResumedGameSkipsTheStartActionsOnly() async throws {
        let overlays = FakeOverlays(), store = try defaults()
        store.set(["/Applications/Notch.app"], forKey: "closedOverlayApps")
        let boost = PlayBoost(defaults: store, overlays: overlays)
        boost.settings.closeOverlays = true;
        boost.gameStarted("zzz", resumed: true)
        #expect(boost.isKeepingAwake && overlays.closed.isEmpty)
        boost.gameEnded("zzz")
        #expect(overlays.opened.map(\.lastPathComponent) == ["Notch.app"])
    }

    @Test func settingsSavedBeforeTheNewOptionsStillLoad() throws {
        let store = try defaults()
        store.set(Data(#"{"closeOverlays":true,"hideOtherApps":false,"keepAwake":true,"startShortcut":"Old"}"#.utf8), forKey: "playBoost")
        let settings = PlayBoost(defaults: store, overlays: FakeOverlays()).settings
        #expect(settings.closeOverlays == true && settings.quitApps == nil && settings.showSummary == nil)
    }
}

@MainActor private final class FakeOverlays: OverlayControlling {
    var closed: [String] = [], opened: [URL] = [], regular = ["Browser", "Notes"]
    func running() -> [OverlayApp] { [OverlayApp(name: "Notch", url: URL(fileURLWithPath: "/Applications/Notch.app"))] }
    func regularApps() -> [OverlayApp] {
        regular.map { OverlayApp(name: $0, url: URL(fileURLWithPath: "/Applications/\($0).app")) }
    }
    func quit(_ apps: [OverlayApp]) { closed += apps.map(\.name) }
    func open(_ urls: [URL]) { opened += urls }
}
