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
    /// Paths of the apps the player picked to quit while a game runs, so it has the Mac to itself.
    var quitApps: [String]?
    /// nil is on: the options below came later.
    var reopenApps: Bool?
    var showLauncher: Bool?
    var showSummary: Bool?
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
    private var hidden: [NSRunningApplication] = []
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
    /// The apps the player can pick to quit: those open now and those already picked.
    func openApps() -> [OverlayApp] {
        let open = overlays.regularApps()
        let picked = (settings.quitApps ?? []).filter { path in !open.contains { $0.url.path == path } }.map { path in
            OverlayApp(name: FileManager.default.displayName(atPath: path), url: URL(fileURLWithPath: path))
        }
        return (open + picked).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Opens the utilities closed for a game again. The list is saved, so they also come back when
    /// Gachapon quit before the game did.
    func reopenOverlays() {
        guard playing.isEmpty, let paths = defaults.stringArray(forKey: Self.closedKey) else { return }
        defaults.removeObject(forKey: Self.closedKey)
        if settings.reopenApps ?? true { overlays.open(paths.map { URL(fileURLWithPath: $0) }) }
    }

    private func closeApps(overlaysOnly: Bool = false) {
        let picked = Set(settings.quitApps ?? [])
        let apps = (settings.closeOverlays == true ? overlays.running() : [])
            + (overlaysOnly || picked.isEmpty ? [] : overlays.regularApps().filter { picked.contains($0.url.path) })
        guard !apps.isEmpty else { return }
        // Saved before anything quits, so a crash in between can't lose the list.
        let paths = Set(defaults.stringArray(forKey: Self.closedKey) ?? []).union(apps.map(\.url.path))
        defaults.set(paths.sorted(), forKey: Self.closedKey)
        overlays.quit(apps)
    }

    func refreshShortcuts() async { availableShortcuts = await shortcuts.list() }

    /// `resumed`: the game was already running when Gachapon opened, so its start actions have run.
    func gameStarted(_ id: String, resumed: Bool = false) async {
        guard playing.insert(id).inserted, playing.count == 1 else { return }
        if settings.keepAwake {
            activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled, .latencyCritical],
                reason: "A game is running")
        }
        guard !resumed else { return }
        if settings.hideOtherApps {
            hidden = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0 != .current && !$0.isHidden }
            hidden.forEach { $0.hide() }
        }
        closeApps()
        if let name = settings.startShortcut { await shortcuts.run(name) }
    }

    /// Utilities that opened while the game was loading are over it too.
    func gameWindowOpened() {
        if !playing.isEmpty { closeApps(overlaysOnly: true) }
    }

    func gameEnded(_ id: String) async {
        guard playing.remove(id) != nil, playing.isEmpty else { return }
        if let activity { ProcessInfo.processInfo.endActivity(activity); self.activity = nil }
        hidden.forEach { $0.unhide() }; hidden = []
        reopenOverlays()
        if let name = settings.endShortcut { await shortcuts.run(name) }
    }
}
