// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import Foundation

/// What Gachapon does on the Mac while a game runs. Game Mode itself is a launch preference.
struct PlayBoostSettings: Codable, Equatable, Sendable {
    var keepAwake = true
    var hideOtherApps = false
    /// Optional so settings saved before this option existed still decode.
    var hideLauncher: Bool?
    /// Closes utilities that keep a window over the game, and opens them again afterwards.
    var closeOverlays: Bool?
    /// Names of the user's Shortcuts, run when the first game starts and the last one ends.
    var startShortcut: String?
    var endShortcut: String?
}

protocol ShortcutRunning: Sendable {
    func list() async -> [String]
    func run(_ name: String) async
}

/// Runs the user's own Shortcuts (for example "Set Focus") through `/usr/bin/shortcuts`.
struct SystemShortcuts: ShortcutRunning {
    func list() async -> [String] {
        await Task.detached {
            let process = Process(), pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            process.arguments = ["list"]
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            guard (try? process.run()) != nil else { return [] }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init).filter { !$0.isEmpty }.sorted()
        }.value
    }
    func run(_ name: String) async {
        await Task.detached {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            process.arguments = ["run", name]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try? process.run()
        }.value
    }
}

@MainActor @Observable final class PlayBoost {
    static let defaultsKey = "playBoost"
    private let defaults: UserDefaults
    private static let closedKey = "closedOverlayApps"
    private let shortcuts: any ShortcutRunning
    private let overlays: any OverlayControlling
    private var activity: (any NSObjectProtocol)?
    private(set) var playing: Set<String> = []
    private(set) var availableShortcuts: [String] = []

    var settings: PlayBoostSettings {
        didSet { if let data = try? JSONEncoder().encode(settings) { defaults.set(data, forKey: Self.defaultsKey) } }
    }

    init(defaults: UserDefaults = .standard, shortcuts: any ShortcutRunning = SystemShortcuts(),
        overlays: (any OverlayControlling)? = nil) {
        self.defaults = defaults; self.shortcuts = shortcuts; self.overlays = overlays ?? SystemOverlays()
        settings = defaults.data(forKey: Self.defaultsKey).flatMap { try? JSONDecoder().decode(PlayBoostSettings.self, from: $0) } ?? PlayBoostSettings()
    }

    var isKeepingAwake: Bool { activity != nil }

    func overlayApps() -> [OverlayApp] { overlays.running() }

    /// Opens the utilities closed for a game again. The list is saved, so they also come back when
    /// Gachapon quit before the game did.
    func reopenOverlays() {
        guard playing.isEmpty, let paths = defaults.stringArray(forKey: Self.closedKey) else { return }
        defaults.removeObject(forKey: Self.closedKey)
        overlays.open(paths.map { URL(fileURLWithPath: $0) })
    }

    private func closeOverlays() {
        let apps = overlays.running()
        guard !apps.isEmpty else { return }
        let paths = Set(defaults.stringArray(forKey: Self.closedKey) ?? []).union(apps.map(\.url.path))
        defaults.set(paths.sorted(), forKey: Self.closedKey)
        overlays.quit(apps)
    }

    func refreshShortcuts() async { availableShortcuts = await shortcuts.list() }

    func gameStarted(_ id: String) async {
        guard playing.insert(id).inserted, playing.count == 1 else { return }
        if settings.keepAwake {
            activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled, .latencyCritical],
                reason: "A game is running")
        }
        if settings.hideLauncher == true { NSApp.hide(nil) }
        if settings.hideOtherApps { NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0 != .current && !$0.isHidden }.forEach { $0.hide() } }
        if settings.closeOverlays == true { closeOverlays() }
        if let name = settings.startShortcut { await shortcuts.run(name) }
    }

    func gameEnded(_ id: String) async {
        guard playing.remove(id) != nil, playing.isEmpty else { return }
        if let activity { ProcessInfo.processInfo.endActivity(activity); self.activity = nil }
        if settings.hideLauncher == true { NSApp.unhide(nil) }
        reopenOverlays()
        if let name = settings.endShortcut { await shortcuts.run(name) }
    }
}
