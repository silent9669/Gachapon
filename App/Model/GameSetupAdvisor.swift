// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Launch
import RuntimeManager

/// One graphics setup a game can run: the layer, and ZZZ's DirectX 12 renderer on D3DMetal.
struct GraphicsSetup: Hashable, Sendable {
    let backend: RuntimeBackend
    let directX12: Bool
}

/// The launch settings that should play smoothest on this Mac, and what they change.
struct GameSetupAdvice: Equatable {
    enum Change: Equatable {
        case graphics(from: GraphicsSetup, to: GraphicsSetup)
        case frameLimit(from: Int?, to: Int?)
        case retina(from: Bool, to: Bool)
        case unlock(from: Bool, to: Bool)
    }

    let settings: LaunchSettings
    let changes: [Change]
}

/// Smoothness first: steady frame pacing beats a higher but uneven frame rate, and the layer that
/// measured fastest on this Mac beats the general default. Display, sound and Discord choices stay.
enum GameSetupAdvisor {
    /// Below this measured rate a 60 FPS limit stutters between 30 and 60; a 30 FPS limit paces evenly.
    static let steadyThreshold = 50.0

    static func setups(for game: String) -> [GraphicsSetup] {
        (Recipes.recipe(for: game)?.supportsDirectX12 == true ? [GraphicsSetup(backend: .d3dmetal, directX12: true)] : [])
            + [GraphicsSetup(backend: .d3dmetal, directX12: false), GraphicsSetup(backend: .dxmt, directX12: false)]
    }

    static func setup(of settings: LaunchSettings, game: String) -> GraphicsSetup {
        GraphicsSetup(backend: settings.backend,
            directX12: settings.backend == .d3dmetal && settings.directX12 && Recipes.recipe(for: game)?.supportsDirectX12 == true)
    }

    /// `measured` holds the mean FPS of this Mac's recent sessions per setup.
    static func advise(game: String, current: LaunchSettings, mac: MacProfile, measured: [GraphicsSetup: Double]) -> GameSetupAdvice {
        let candidates = setups(for: game)
        let tested = candidates.filter { measured[$0] != nil }
        // One measurement can't rank setups; until two are measured, Apple's D3DMetal is the default.
        let best = tested.count > 1 ? tested.max { measured[$0]! < measured[$1]! }! : candidates[0]
        var settings = current
        settings.backend = best.backend
        if best.backend == .d3dmetal { settings.directX12 = best.directX12 }
        let fps = measured[best]
        let steady = mac.lowPowerMode || (fps.map { $0 < steadyThreshold } ?? false)
        if steady {
            settings.frameLimit = 30; settings.unlockFPS = false
        } else if !current.unlockFPS {
            settings.frameLimit = 60
        }
        // Retina draws four times the pixels; only a Max or Ultra with room to spare keeps it.
        if !(mac.tier >= .max && mac.memoryGB >= 32) || steady { settings.retina = false }

        var changes: [GameSetupAdvice.Change] = []
        let from = setup(of: current, game: game), to = setup(of: settings, game: game)
        if from != to { changes.append(.graphics(from: from, to: to)) }
        if current.frameLimit != settings.frameLimit { changes.append(.frameLimit(from: current.frameLimit, to: settings.frameLimit)) }
        if current.retina != settings.retina { changes.append(.retina(from: current.retina, to: settings.retina)) }
        if current.unlockFPS != settings.unlockFPS { changes.append(.unlock(from: current.unlockFPS, to: settings.unlockFPS)) }
        return GameSetupAdvice(settings: settings, changes: changes)
    }
}
