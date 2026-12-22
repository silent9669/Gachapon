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
        case gameGraphics(from: GameGraphicsLevel?, to: GameGraphicsLevel?)
        case fullscreen(from: Bool?, to: Bool?)
    }

    let settings: LaunchSettings
    let changes: [Change]
    /// The graphics setup is one this Mac hasn't measured yet: a session on it lets the next
    /// advice compare.
    var trying = false
}

/// Smoothness first: steady frame pacing beats a higher but uneven frame rate, and the layer that
/// measured fastest on this Mac beats the general default. Display, sound and Discord choices stay.
enum GameSetupAdvisor {
    /// Below this measured rate a 60 FPS limit stutters between 30 and 60; a 30 FPS limit paces evenly.
    static let steadyThreshold = 50.0

    /// The even limit under 60: 40 when the display refreshes a multiple of it and the game averages
    /// above it with some room for its dips, else 30.
    static func evenLimit(fps: Double?, refreshRate: Double?) -> Int {
        guard let fps, fps >= 45, let refreshRate, refreshRate > 0, FrameLimitPolicy.applies(limit: 40, refreshRate: refreshRate) else { return 30 }
        return 40
    }

    static func setups(for game: String) -> [GraphicsSetup] {
        (Recipes.recipe(for: game)?.supportsDirectX12 == true ? [GraphicsSetup(backend: .d3dmetal, directX12: true)] : [])
            + [GraphicsSetup(backend: .d3dmetal, directX12: false), GraphicsSetup(backend: .dxmt, directX12: false)]
    }

    static func setup(of settings: LaunchSettings, game: String) -> GraphicsSetup {
        GraphicsSetup(backend: settings.backend,
            directX12: settings.backend == .d3dmetal && settings.directX12 && Recipes.recipe(for: game)?.supportsDirectX12 == true)
    }

    struct LevelStats: Equatable {
        let fps: Double
        let gpuMilliseconds: Double
    }

    /// `measured` holds the mean FPS of this Mac's recent sessions per setup; `atLevel` those of the
    /// current setup at the in-game graphics level Gachapon set.
    static func advise(game: String, current: LaunchSettings, mac: MacProfile, measured: [GraphicsSetup: Double],
        atLevel: LevelStats? = nil, refreshRate: Double? = nil) -> GameSetupAdvice {
        let candidates = setups(for: game)
        let from = setup(of: current, game: game)
        var best = candidates[0], trying = false
        // Until something is measured, Apple's D3DMetal is the default.
        if let fastest = candidates.filter({ measured[$0] != nil }).max(by: { measured[$0]! < measured[$1]! }) {
            if measured[fastest]! < steadyThreshold, let untried = candidates.first(where: { measured[$0] == nil }) {
                // Everything measured is slow: the next session tries a setup this Mac hasn't measured.
                best = untried; trying = true
            } else if let used = measured[from], measured[fastest]! - used < 2 {
                // A couple of frames wouldn't be felt; the setup in use stays.
                best = from
            } else {
                best = fastest
            }
        }
        var settings = current
        settings.backend = best.backend
        if best.backend == .d3dmetal { settings.directX12 = best.directX12 }
        // The game's own graphics, on a setup that stays: a step down before an even 30 FPS limit, and a
        // step up only with half the frame time to spare, so the level doesn't swing back and forth.
        let levels = LaunchResolver.gameGraphicsSettings(game).map { $0 != .screenOnly } ?? false
        var stepped = false
        if levels, !trying, best == from {
            // A limit under 60 leaves the GPU room it wouldn't have at 60.
            let limit = Double(current.unlockFPS ? current.unlockTarget : max(current.frameLimit ?? 60, 60))
            if let level = current.gameGraphics, let stats = atLevel {
                if stats.fps < steadyThreshold, let lower = level.lower {
                    settings.gameGraphics = lower; stepped = true
                } else if stats.fps >= 0.95 * limit, stats.gpuMilliseconds < 500 / limit, let higher = level.higher {
                    settings.gameGraphics = higher
                }
            } else if current.gameGraphics == nil, let fps = measured[best], fps < steadyThreshold {
                settings.gameGraphics = fps < 40 ? .low : .medium; stepped = true
            }
        }
        // Game Mode engages only while the game is fullscreen.
        if current.fullscreen == nil, !current.discordDetection, LaunchResolver.gameGraphicsSettings(game) != nil { settings.fullscreen = true }
        let fps = trying || stepped ? nil : (levels && current.gameGraphics != nil ? atLevel?.fps : measured[best])
        let steady = mac.lowPowerMode || (fps.map { $0 < steadyThreshold } ?? false)
        if steady {
            settings.frameLimit = mac.lowPowerMode ? 30 : evenLimit(fps: fps, refreshRate: refreshRate); settings.unlockFPS = false
        } else if !current.unlockFPS {
            settings.frameLimit = 60
        }
        // Retina draws four times the pixels; only a Max or Ultra with room to spare keeps it.
        if !(mac.tier >= .max && mac.memoryGB >= 32) || steady { settings.retina = false }

        var changes: [GameSetupAdvice.Change] = []
        let to = setup(of: settings, game: game)
        if from != to { changes.append(.graphics(from: from, to: to)) }
        if current.frameLimit != settings.frameLimit { changes.append(.frameLimit(from: current.frameLimit, to: settings.frameLimit)) }
        if current.retina != settings.retina { changes.append(.retina(from: current.retina, to: settings.retina)) }
        if current.unlockFPS != settings.unlockFPS { changes.append(.unlock(from: current.unlockFPS, to: settings.unlockFPS)) }
        if current.gameGraphics != settings.gameGraphics { changes.append(.gameGraphics(from: current.gameGraphics, to: settings.gameGraphics)) }
        if current.fullscreen != settings.fullscreen { changes.append(.fullscreen(from: current.fullscreen, to: settings.fullscreen)) }
        return GameSetupAdvice(settings: settings, changes: changes, trying: trying)
    }
}
