// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Launch
import LauncherCore

/// What Gachapon shows once a game quits: the time played, then how it ran.
struct SessionSummary: Identifiable, Equatable {
    let id = UUID()
    let game: String
    let start: Date
    let end: Date
    var sample: PerformanceSample?
    var measuring: Bool
    var seconds: TimeInterval { end.timeIntervalSince(start) }
}

/// The settings before the last Optimize and how the game ran on them.
struct OptimizeUndo: Codable, Equatable {
    let previous: LaunchSettings
    let applied: LaunchSettings
    let pace: Double?
}

@MainActor extension AppModel {
    /// Notes how a session started, for its measurement and summary. A session picked up again after
    /// Gachapon restarted uses the settings it was launched with.
    func beginPlaySession(_ id: String, start: Date = .now, settings: LaunchSettings) {
        // `.running` can arrive again after uncertain supervision; the session keeps its start.
        guard performanceStarts[id] == nil else { return }
        performanceStarts[id] = (start, settings.engine(for: id).label ?? settings.backend.rawValue, GameSetupAdvisor.setup(of: settings, game: id).directX12,
            settings.unlockFPS ? settings.unlockTarget : settings.frameLimit, settings.graphicsLabel, settings.resolutionScale)
    }

    /// Runs once per session, whichever path saw the game end first.
    func finishPlaySession(_ id: String, end: Date = .now) {
        guard let start = performanceStarts[id]?.date else { return }
        // Shorter than a minute is a failed start, not a session.
        let measures = defaults != nil && GamePerformance.range(start: start, end: end) != nil
        if playBoost.settings.showSummary ?? true, end.timeIntervalSince(start) >= 60 {
            sessionSummary = SessionSummary(game: id, start: start, end: end, measuring: measures)
        }
        if measures { measurePerformance(id, end: end) } else { performanceStarts[id] = nil; sessionGraphics[id] = nil }
        playBoost.gameEnded(id)
        UISound.play(.finish)
    }

    func finishMeasuring(_ id: String, _ sample: PerformanceSample?) {
        guard sessionSummary?.game == id, sessionSummary?.measuring == true else { return }
        sessionSummary?.sample = sample; sessionSummary?.measuring = false
    }

    /// Puts the game's compiled shaders in memory while Wine is being prepared.
    func preloadShaders(_ id: String) {
        guard let defaults, defaults.object(forKey: ShaderCache.preloadKey) as? Bool ?? true,
              let game = GameDefinition.find(id), let cache = ShaderCache.system else { return }
        Task.detached(priority: .userInitiated) { await cache.preload(game) }
    }

    // MARK: - Optimize undo

    private static let undoKey = "optimizeUndo"

    static func loadOptimizeUndo(_ defaults: UserDefaults?) -> [String: OptimizeUndo] {
        defaults?.data(forKey: undoKey).flatMap { try? JSONDecoder().decode([String: OptimizeUndo].self, from: $0) } ?? [:]
    }

    /// Nil once the player changed the settings by hand: undoing would lose that choice.
    func optimizeUndo(for id: String) -> OptimizeUndo? {
        optimizeUndos[id].flatMap { $0.applied == launchSettings(for: id) ? $0 : nil }
    }

    func setOptimizeUndo(_ undo: OptimizeUndo?, for id: String) {
        optimizeUndos[id] = undo
        if let data = try? JSONEncoder().encode(optimizeUndos) { defaults?.set(data, forKey: Self.undoKey) }
    }

    func undoOptimization(_ id: String) {
        guard let undo = optimizeUndo(for: id) else { return }
        do { try saveLaunchSettings(undo.previous, for: id); setOptimizeUndo(nil, for: id) } catch { show(error) }
    }
}
