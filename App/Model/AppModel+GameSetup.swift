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

    /// The mean FPS of this Mac's last five sessions per graphics setup.
    func measuredSetups(for gameID: String) -> [GraphicsSetup: Double] {
        var result: [GraphicsSetup: Double] = [:]
        for setup in GameSetupAdvisor.setups(for: gameID) {
            result[setup] = performance(for: gameID, backend: setup.backend, directX12: setup.directX12)?.fps
        }
        return result
    }

    func setupAdvice(for gameID: String, mac: MacProfile = .current()) -> GameSetupAdvice {
        GameSetupAdvisor.advise(game: gameID, current: launchSettings(for: gameID), mac: mac, measured: measuredSetups(for: gameID))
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
}
