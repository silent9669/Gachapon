// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Launch
import LauncherCore
import RuntimeManager

@MainActor extension AppModel {
    /// The refresh rate of the display the game opens on.
    func refreshRate(for gameID: String) -> Double? {
        let chosen = launchSettings(for: gameID).display?.id
        return (connectedDisplays.first { $0.id == chosen } ?? connectedDisplays.first { $0.isMain })?.refreshRate
    }

    /// The sessions that show how fast a setup runs, oldest first. Older than a month they describe
    /// another version of the game, so a slow setup gets another try.
    private func evidence(for gameID: String, setup: GraphicsSetup, engine: GameEngine = .rosetta) -> [PerformanceSample] {
        let since = Date.now.addingTimeInterval(-30 * 86_400)
        return performanceSamples.filter {
            $0.game == gameID && $0.backend == engine.label ?? setup.backend.rawValue && ($0.directX12 ?? false) == setup.directX12 && $0.date > since && !$0.heldLow
        }
    }

    /// The preset applied last while its settings still hold, else Automatic.
    func optimizePreset(for gameID: String, mac: MacProfile = .current()) -> OptimizePreset {
        guard let saved = defaults?.string(forKey: "optimizePreset.\(gameID)").flatMap(OptimizePreset.init),
              setupAdvice(for: gameID, preset: saved, mac: mac).changes.isEmpty else { return .automatic }
        return saved
    }

    func setOptimizePreset(_ preset: OptimizePreset, for gameID: String) {
        defaults?.set(preset.rawValue, forKey: "optimizePreset.\(gameID)")
    }

    /// Reads the game's saved graphics choices, off the main actor. Nil for games Gachapon can't read.
    func readInGameGraphics(_ gameID: String) async -> InGameGraphics? {
        guard let kind = LaunchResolver.gameGraphicsSettings(gameID), kind != .screenOnly, let record = gameRecord(gameID),
              let game = GameDefinition.find(gameID) else { return nil }
        let install = record.installPath, support = paths.root, prefixes = paths.prefixes
        let folder = "\(gameID)-\(launchSettings(for: gameID).backend.rawValue)-"
        return await Task.detached(priority: .utility) {
            // The graphics layer's prefix last written to: a runtime update starts a new one.
            let found = (try? FileManager.default.contentsOfDirectory(at: prefixes, includingPropertiesForKeys: nil))?
                .filter { $0.lastPathComponent.hasPrefix(folder) } ?? []
            let written = { (url: URL) in
                (try? url.appendingPathComponent("user.reg").resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            }
            return InGameGraphics.read(game: game, settings: kind, installRoot: install, prefix: found.max { written($0) < written($1) }, supportRoot: support)
        }.value
    }

    func refreshInGameGraphics(_ gameID: String) async {
        inGameGraphics[gameID] = await readInGameGraphics(gameID)
    }

    /// The game's graphics choices a launch with these settings leaves it with.
    func graphicsDetails(for gameID: String, settings: LaunchSettings) -> [String: Int]? {
        guard let kind = LaunchResolver.gameGraphicsSettings(gameID) else { return nil }
        let next = inGameGraphics[gameID]?.next(level: settings.gameGraphics, options: LaunchResolver.inGameOptions(gameID, settings: settings), settings: kind)
        return kind == .zenless ? next.map { ZenlessGraphics.matching($0, dlss: LaunchResolver.usesDLSS(gameID, settings: settings)) } : next
    }

    /// Whether other windows covered the game in most of its last three measured sessions.
    func coveredByOverlays(_ gameID: String) -> Bool {
        let shares = performanceSamples.filter { $0.game == gameID }.compactMap(\.direct).suffix(3)
        return !shares.isEmpty && shares.reduce(0, +) / Double(shares.count) < 0.5
    }

    /// The mean pace of this Mac's last five sessions per graphics setup. A limit hides how fast a
    /// setup can go, so when at least half of them ran below their limit, only those count.
    func measuredSetups(for gameID: String) -> [GraphicsSetup: Double] {
        var result: [GraphicsSetup: Double] = [:]
        // Older samples only have the mean, which is higher than the pace of the same session.
        let paced = performanceSamples.contains { $0.game == gameID && $0.low != nil }
        for setup in GameSetupAdvisor.setups(for: gameID) {
            let sessions = evidence(for: gameID, setup: setup)
            // Generated frames raise the count without the setup running any faster.
            let rendered = sessions.filter { !$0.generatesFrames }, all = rendered.isEmpty ? sessions : rendered, known = all.filter { $0.low != nil }
            // Sessions without another app's window over the game show the setup itself.
            let direct = known.filter { ($0.direct ?? 0) >= 0.5 }
            let recent = (!direct.isEmpty ? direct : known.isEmpty ? all : known).suffix(5), free = recent.filter { !$0.capped }
            let counted = !free.isEmpty && free.count * 2 >= recent.count ? Array(free) : Array(recent)
            if !counted.isEmpty { result[setup] = counted.map(\.pace).reduce(0, +) / Double(counted.count) * (paced && known.isEmpty ? 0.75 : 1) }
        }
        return result
    }

    /// Sessions recorded before super resolution or frame generation was read compare with those that had it off.
    nonisolated static func withoutIdleUpscaler(_ graphics: [String: Int]) -> [String: Int] {
        var graphics = graphics
        if graphics[ZenlessGraphics.frameGeneration] == 0 { graphics[ZenlessGraphics.frameGeneration] = nil }
        return graphics[ZenlessGraphics.Entry.upscaler.rawValue] ?? 0 != 0 ? graphics
            : graphics.filter { ZenlessGraphics.Entry(rawValue: $0.key)?.isUpscaler != true }
    }

    /// The mean pace and GPU time of the last three sessions like these settings: the same setup and
    /// resolution, and every in-game graphics choice the same. Sessions recorded without their choices
    /// count by the level Gachapon set.
    func measured(for gameID: String, settings: LaunchSettings) -> GameSetupAdvisor.LevelStats? {
        let sessions = evidence(for: gameID, setup: GameSetupAdvisor.setup(of: settings, game: gameID), engine: settings.engine(for: gameID)).filter { $0.resolutionScale == settings.resolutionScale }
        let details = graphicsDetails(for: gameID, settings: settings).map(Self.withoutIdleUpscaler)
        var same = details.map { details in sessions.filter { $0.graphics.map(Self.withoutIdleUpscaler) == details } } ?? []
        if same.isEmpty, settings.graphicsLabel != nil || settings.resolutionScale != nil {
            same = sessions.filter { $0.graphicsLevel == settings.graphicsLabel && ($0.graphics == nil || details == nil) }
        }
        let direct = same.filter { ($0.direct ?? 0) >= 0.5 }
        let recent = (direct.isEmpty ? same : direct).suffix(3)
        guard !recent.isEmpty else { return nil }
        let count = Double(recent.count)
        return .init(fps: recent.map(\.pace).reduce(0, +) / count, gpuMilliseconds: recent.map(\.gpuMilliseconds).reduce(0, +) / count)
    }

    func setupAdvice(for gameID: String, preset: OptimizePreset = .automatic, mac: MacProfile = .current()) -> GameSetupAdvice {
        let current = launchSettings(for: gameID)
        return GameSetupAdvisor.advise(preset, game: gameID, current: current, mac: mac, measured: measuredSetups(for: gameID),
            atLevel: measured(for: gameID, settings: current), refreshRate: refreshRate(for: gameID), covered: coveredByOverlays(gameID),
            undo: optimizeUndo(for: gameID),
            generatesFrames: graphicsDetails(for: gameID, settings: current)?[ZenlessGraphics.frameGeneration] ?? 0 != 0, paceAt: { self.measured(for: gameID, settings: $0)?.fps })
    }

    /// Applies the advice, turns Game Mode on, installs dependency updates and then what the game still needs.
    func applySetup(for gameID: String, advice: GameSetupAdvice) {
        if !advice.changes.isEmpty {
            do { try saveLaunchSettings(advice.settings, for: gameID) } catch { show(error); return }
        }
        if !gameModeEnabled && !advice.settings.discordDetection { gameModeEnabled = true }
        if availableRuntimeUpdates.isEmpty {
            installRecommended(for: gameID)
        } else {
            setupAfterRuntimeUpdates = gameID
            updateAllRuntimes()
        }
    }

    /// How the game ran lately on the settings it has now, or at least on their graphics setup.
    func currentPace(_ id: String) -> Double? {
        let settings = launchSettings(for: id)
        return measured(for: id, settings: settings)?.fps ?? measuredSetups(for: id)[GameSetupAdvisor.setup(of: settings, game: id)]
    }

    /// Installed games whose current setup measured slow and that Optimize has something better for.
    var slowGames: [LauncherGame] {
        optimizationAdvice().filter { item in
            guard let fps = currentPace(item.game.id) else { return false }
            return fps < GameSetupAdvisor.steadyThreshold && !item.advice.changes.isEmpty
        }.map(\.game)
    }

    /// Optimize: the advice for every installed game in view.
    func optimizationAdvice(mac: MacProfile = .current()) -> [(game: LauncherGame, advice: GameSetupAdvice)] {
        visibleGames.filter { gameRecord($0.id) != nil && Recipes.recipe(for: $0.id) != nil }.map { ($0, setupAdvice(for: $0.id, mac: mac)) }
    }

    /// Optimize in one step: the advice, Game Mode, dependency updates, then whatever those games still need.
    func applyOptimization(_ advice: [(game: LauncherGame, advice: GameSetupAdvice)]) {
        for item in advice where !item.advice.changes.isEmpty {
            let id = item.game.id, previous = launchSettings(for: id), pace = currentPace(id)
            do { try saveLaunchSettings(item.advice.settings, for: id) } catch { show(error); return }
            setOptimizeUndo(OptimizeUndo(previous: previous, applied: item.advice.settings, pace: pace), for: id)
        }
        if !gameModeEnabled && advice.contains(where: { !$0.advice.settings.discordDetection }) { gameModeEnabled = true }
        let games = advice.map(\.game.id)
        if availableRuntimeUpdates.isEmpty {
            setUpRuntimes(for: games)
        } else {
            setUpAfterRuntimeUpdates = games
            updateAllRuntimes()
        }
    }
}
