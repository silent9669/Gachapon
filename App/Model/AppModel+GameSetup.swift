// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Launch

@MainActor extension AppModel {
    /// The refresh rate of the display the game opens on.
    func refreshRate(for gameID: String) -> Double? {
        let chosen = launchSettings(for: gameID).display?.id
        return (connectedDisplays.first { $0.id == chosen } ?? connectedDisplays.first { $0.isMain })?.refreshRate
    }

    /// The sessions that show how fast a setup runs, oldest first. Older than a month they describe
    /// another version of the game, so a slow setup gets another try.
    private func evidence(for gameID: String, setup: GraphicsSetup) -> [PerformanceSample] {
        let since = Date.now.addingTimeInterval(-30 * 86_400)
        return performanceSamples.filter {
            $0.game == gameID && $0.backend == setup.backend.rawValue && ($0.directX12 ?? false) == setup.directX12 && $0.date > since && !$0.heldLow
        }
    }

    /// The mean FPS of this Mac's last five sessions per graphics setup. A limit hides how fast a
    /// setup can go, so when at least half of them ran below their limit, only those count.
    func measuredSetups(for gameID: String) -> [GraphicsSetup: Double] {
        var result: [GraphicsSetup: Double] = [:]
        for setup in GameSetupAdvisor.setups(for: gameID) {
            let recent = evidence(for: gameID, setup: setup).suffix(5), free = recent.filter { !$0.capped }
            let counted = !free.isEmpty && free.count * 2 >= recent.count ? Array(free) : Array(recent)
            if !counted.isEmpty { result[setup] = counted.map(\.fps).reduce(0, +) / Double(counted.count) }
        }
        return result
    }

    /// The mean FPS and GPU time of the last three sessions with the game's current setup and the
    /// in-game graphics level Gachapon set.
    func measuredAtLevel(for gameID: String) -> GameSetupAdvisor.LevelStats? {
        let settings = launchSettings(for: gameID)
        guard let level = settings.gameGraphics else { return nil }
        let setup = GameSetupAdvisor.setup(of: settings, game: gameID)
        let recent = evidence(for: gameID, setup: setup).filter { $0.graphicsLevel == level.rawValue }.suffix(3)
        guard !recent.isEmpty else { return nil }
        let count = Double(recent.count)
        return .init(fps: recent.map(\.fps).reduce(0, +) / count, gpuMilliseconds: recent.map(\.gpuMilliseconds).reduce(0, +) / count)
    }

    func setupAdvice(for gameID: String, mac: MacProfile = .current()) -> GameSetupAdvice {
        GameSetupAdvisor.advise(game: gameID, current: launchSettings(for: gameID), mac: mac, measured: measuredSetups(for: gameID),
            atLevel: measuredAtLevel(for: gameID), refreshRate: refreshRate(for: gameID))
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

    /// Whether an installed game's current setup measured slow and Optimize has something better for it.
    var hasSlowGame: Bool {
        optimizationAdvice().contains { item in
            let used = GameSetupAdvisor.setup(of: launchSettings(for: item.game.id), game: item.game.id)
            guard let fps = measuredAtLevel(for: item.game.id)?.fps ?? measuredSetups(for: item.game.id)[used] else { return false }
            return fps < GameSetupAdvisor.steadyThreshold && !item.advice.changes.isEmpty
        }
    }

    /// Optimize: the advice for every installed game in view.
    func optimizationAdvice(mac: MacProfile = .current()) -> [(game: LauncherGame, advice: GameSetupAdvice)] {
        visibleGames.filter { gameRecord($0.id) != nil && Recipes.recipe(for: $0.id) != nil }.map { ($0, setupAdvice(for: $0.id, mac: mac)) }
    }

    /// Optimize in one step: every game's advice, Game Mode, dependency updates, then whatever those games still need.
    func applyOptimization(_ advice: [(game: LauncherGame, advice: GameSetupAdvice)]) {
        for item in advice where !item.advice.changes.isEmpty {
            do { try saveLaunchSettings(item.advice.settings, for: item.game.id) } catch { show(error); return }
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
