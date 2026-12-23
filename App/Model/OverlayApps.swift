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
    func quit(_ apps: [OverlayApp])
    func open(_ urls: [URL])
}

@MainActor struct SystemOverlays: OverlayControlling {
    func running() -> [OverlayApp] { applications().map(\.overlay) }

    func quit(_ apps: [OverlayApp]) {
        for item in applications() where apps.contains(item.overlay) { item.app.terminate() }
    }

    func open(_ urls: [URL]) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        for url in urls { NSWorkspace.shared.openApplication(at: url, configuration: configuration) }
    }

    /// Only background utilities outside macOS itself: an app with a Dock icon can hold unsaved work.
    private func applications() -> [(app: NSRunningApplication, overlay: OverlayApp)] {
        guard let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] else { return [] }
        let above = Set(windows.compactMap { window -> pid_t? in
            // Panels that stay above the menu bar also stay above a fullscreen game.
            guard let layer = window[kCGWindowLayer as String] as? Int, layer > NSWindow.Level.mainMenu.rawValue else { return nil }
            return window[kCGWindowOwnerPID as String] as? pid_t
        })
        return above.sorted().compactMap { pid in
            guard pid != getpid(), let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy != .regular,
                  let url = app.bundleURL, !url.path.hasPrefix("/System/") else { return nil }
            return (app, OverlayApp(name: app.localizedName ?? url.deletingPathExtension().lastPathComponent, url: url))
        }
    }
}
