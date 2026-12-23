// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit

/// A menu-bar or notch utility that keeps a window above every other one.
struct OverlayApp: Equatable, Sendable {
    let name: String
    let url: URL
}

/// A window over the game, even a tiny transparent one, stops macOS from showing the game's frames
/// directly. Finds the utilities that keep one on screen, closes them and opens them again.
@MainActor protocol OverlayControlling {
    func running() -> [OverlayApp]
    /// Open apps with a Dock icon.
    func regularApps() -> [OverlayApp]
    func quit(_ apps: [OverlayApp])
    func open(_ urls: [URL])
}

@MainActor struct SystemOverlays: OverlayControlling {
    func regularApps() -> [OverlayApp] {
        NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0 != .current && $0.bundleIdentifier != "com.apple.finder"
        }.compactMap(Self.overlay)
    }


    func quit(_ apps: [OverlayApp]) {
        // A normal quit: an app with unsaved work still asks.
        for app in NSWorkspace.shared.runningApplications where app.bundleURL.map({ url in apps.contains { $0.url == url } }) == true { app.terminate() }
    }

    func open(_ urls: [URL]) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        for url in urls { NSWorkspace.shared.openApplication(at: url, configuration: configuration) }
    }

    /// Only background utilities outside macOS itself: an app with a Dock icon can hold unsaved work.
    func running() -> [OverlayApp] {
        guard let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] else { return [] }
        let above = Set(windows.compactMap { window -> pid_t? in
            // Panels that stay above the menu bar also stay above a fullscreen game.
            guard let layer = window[kCGWindowLayer as String] as? Int, layer > NSWindow.Level.mainMenu.rawValue else { return nil }
            return window[kCGWindowOwnerPID as String] as? pid_t
        })
        return above.sorted().compactMap { pid in
            guard pid != getpid(), let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy != .regular,
                  app.bundleURL?.path.hasPrefix("/System/") == false else { return nil }
            return Self.overlay(app)
        }
    }

    private static func overlay(_ app: NSRunningApplication) -> OverlayApp? {
        app.bundleURL.map { OverlayApp(name: app.localizedName ?? $0.deletingPathExtension().lastPathComponent, url: $0) }
    }
}
