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

extension LaunchSettings {
    /// ZZZ's super resolution among the single in-game choices.
    var upscaler: [String: Int] {
        get { (inGameOptions ?? [:]).filter { ZenlessGraphics.Entry(rawValue: $0.key)?.isUpscaler == true } }
        set { let all = (inGameOptions ?? [:]).filter { ZenlessGraphics.Entry(rawValue: $0.key)?.isUpscaler != true }.merging(newValue) { $1 }; inGameOptions = all.isEmpty ? nil : all }
    }

    /// The other single choices, which a graphics level replaces.
    var menuOptions: [String: Int]? {
        get { let menu = (inGameOptions ?? [:]).filter { ZenlessGraphics.Entry(rawValue: $0.key)?.isSeparate != true }; return menu.isEmpty ? nil : menu }
        set { let all = (newValue ?? [:]).merging((inGameOptions ?? [:]).filter { ZenlessGraphics.Entry(rawValue: $0.key)?.isSeparate == true }) { $1 }; inGameOptions = all.isEmpty ? nil : all }
    }

    static let balancedUpscaler = Dictionary(uniqueKeysWithValues: ZenlessGraphics.balancedUpscaler.map { ($0.key.rawValue, $0.value) })
    /// FSR drawing 67% of each side.
    static let qualityUpscaler = balancedUpscaler.merging([ZenlessGraphics.Entry.upscalerQuality.rawValue: 3]) { $1 }
}

/// The choices in Optimize.
enum OptimizePreset: String, CaseIterable, Sendable { case automatic, frameRate, balanced, quality, battery }

/// What the advice gives up first when a game runs slow.
enum OptimizeGoal: Sendable {
    /// Lowers the game's graphics and resolution to hold the frame rate.
    case frameRate
    /// Keeps the picture and lowers the frame limit to one the Mac holds evenly.
    case quality
}

/// The launch settings that should play smoothest on this Mac, and what they change.
struct GameSetupAdvice: Equatable {
    enum Change: Equatable {
        case graphics(from: GraphicsSetup, to: GraphicsSetup)
        case frameLimit(from: Int?, to: Int?)
        case retina(from: Bool, to: Bool)
        case unlock(from: Bool, to: Bool)
        case gameGraphics(from: GameGraphicsLevel?, to: GameGraphicsLevel?)
        /// Single choices in the game's menu give way to a level.
        case customGraphics(from: [String: Int], level: GameGraphicsLevel?, to: GameGraphicsLevel?)
        /// ZZZ's super resolution entries.
        case upscaler(from: [String: Int], to: [String: Int])
        case fullscreen(from: Bool?, to: Bool?)
        case resolution(from: Int?, to: Int?)

        /// Puts the current value back, for a change the player doesn't want.
        func revert(_ settings: inout LaunchSettings) {
            switch self {
            case .graphics(let from, _): settings.backend = from.backend; if from.backend == .d3dmetal { settings.directX12 = from.directX12 }
            case .frameLimit(let from, _): settings.frameLimit = from
            case .retina(let from, _): settings.retina = from
            case .unlock(let from, _): settings.unlockFPS = from
            case .gameGraphics(let from, _): settings.gameGraphics = from
            case .customGraphics(let from, let level, _): settings.gameGraphics = level; settings.menuOptions = from
            case .upscaler(let from, _): settings.upscaler = from
            case .fullscreen(let from, _): settings.fullscreen = from
            case .resolution(let from, _): settings.resolutionScale = from
            }
        }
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
        guard let fps, fps >= 42, let refreshRate, refreshRate > 0, FrameLimitPolicy.applies(limit: 40, refreshRate: refreshRate) else { return 30 }
        return 40
    }

    /// 60, or the higher limit the player chose.
    static func fullLimit(_ settings: LaunchSettings) -> Int { max(settings.frameLimit ?? 60, 60) }

    /// The highest limit the display shows evenly.
    static func highestLimit(refreshRate: Double?) -> Int {
        guard let refreshRate, refreshRate > 0 else { return 60 }
        return LaunchSettings.frameLimits.last { $0 >= 60 && FrameLimitPolicy.applies(limit: $0, refreshRate: refreshRate) } ?? 60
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

    /// The next resolution down that should reach 60: GPU time follows the pixel count. Below 70%
    /// text gets hard to read, so only the player goes there.
    static func lowerResolution(from scale: Int, fps: Double) -> Int? {
        let wanted = Double(scale) * (fps / 55).squareRoot()
        let lower = LaunchSettings.resolutionScales.filter { $0 < scale && $0 >= 70 }
        return lower.first { Double($0) <= wanted } ?? lower.last
    }

    /// The in-game graphics and resolution of some settings, comparable by how much the GPU draws.
    /// The game's own graphics count as the best picture.
    private static func picture(_ settings: LaunchSettings) -> (level: Int, scale: Int) {
        (settings.gameGraphics.flatMap { GameGraphicsLevel.allCases.firstIndex(of: $0) } ?? GameGraphicsLevel.allCases.count, settings.resolutionScale ?? 100)
    }

    /// Whether `other` draws more than `settings` and nothing less.
    static func hasBetterPicture(_ other: LaunchSettings, than settings: LaunchSettings) -> Bool {
        let a = picture(other), b = picture(settings)
        return a != b && a.level >= b.level && a.scale >= b.scale
    }

    /// The next simpler pictures: lower graphics at this resolution, or lower resolutions once the graphics are at the bottom.
    private static func simplerPictures(_ settings: LaunchSettings, levels: Bool) -> [LaunchSettings] {
        if levels, settings.gameGraphics != .lowest {
            return GameGraphicsLevel.allCases.filter { $0 < settings.gameGraphics ?? .high }.map { var next = settings; next.gameGraphics = $0; next.menuOptions = nil; return next }
        }
        return LaunchSettings.resolutionScales.filter { $0 < settings.resolutionScale ?? 100 }.map { var next = settings; next.resolutionScale = $0; return next }
    }

    /// `measured` holds the pace of this Mac's recent sessions per setup; `atLevel` those of the
    /// current setup at the in-game graphics level and resolution Gachapon set. `covered` means other
    /// windows were over the game, so its sessions say little about the setup. `undo` is what the last
    /// Optimize changed and `paceAt` the measured pace of any settings: when a simpler picture ran no
    /// faster, the processor or loading holds the game back, and the better picture costs nothing.
    /// With `generatesFrames` a limit counts generated frames too, so one under 60 would halve what it promises.
    static func advise(game: String, current: LaunchSettings, mac: MacProfile, measured: [GraphicsSetup: Double],
        atLevel: LevelStats? = nil, refreshRate: Double? = nil, goal: OptimizeGoal = .frameRate, covered: Bool = false,
        undo: OptimizeUndo? = nil, generatesFrames: Bool = false, paceAt: (LaunchSettings) -> Double? = { _ in nil }) -> GameSetupAdvice {
        let candidates = setups(for: game)
        let from = setup(of: current, game: game)
        var best = candidates[0], trying = false
        // Until something is measured, Apple's D3DMetal is the default.
        if covered, measured[from] != nil {
            best = from
        } else if let fastest = candidates.filter({ measured[$0] != nil }).max(by: { measured[$0]! < measured[$1]! }) {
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
        // On a setup that stays, the game's own graphics and then its resolution step down before an even
        // limit under 60, and step up only with half the frame time to spare, so the level doesn't swing back and forth.
        let levels = LaunchResolver.gameGraphicsSettings(game).map { $0 != .screenOnly } ?? false
        let tuned = (levels && current.graphicsLabel != nil) || current.resolutionScale != nil
        let pace = best == from ? atLevel?.fps ?? (tuned ? nil : measured[best]) : measured[best]
        var stepped = false
        if !trying, best == from, goal == .frameRate, let pace {
            // A limit under 60 leaves the GPU room it wouldn't have at 60.
            let limit = Double(current.unlockFPS ? current.unlockTarget : max(current.frameLimit ?? 60, 60))
            if pace < steadyThreshold {
                if let undo, let before = undo.pace, pace < before * 1.05, setup(of: undo.previous, game: game) == from, hasBetterPicture(undo.previous, than: current) {
                    settings.gameGraphics = undo.previous.gameGraphics; settings.inGameOptions = undo.previous.inGameOptions
                    settings.resolutionScale = undo.previous.resolutionScale
                } else if simplerPictures(current, levels: levels).contains(where: { paceAt($0).map { $0 < pace * 1.05 } ?? false }) {
                    // Already tried: only an even limit helps.
                } else if levels, current.gameGraphics != .lowest {
                    settings.gameGraphics = current.gameGraphics.map { $0.lower ?? $0 } ?? (pace < 40 ? .low : .medium); settings.menuOptions = nil; stepped = true
                } else if LaunchResolver.supportsUpscaler(game, settings: settings), current.upscaler.isEmpty {
                    // Super resolution draws fewer pixels too, but keeps the text sharp.
                    settings.upscaler = LaunchSettings.balancedUpscaler; stepped = true
                } else if current.fullscreen != false, let scale = lowerResolution(from: current.resolutionScale ?? 100, fps: pace) {
                    settings.resolutionScale = scale; stepped = true
                }
            } else if !best.directX12, let stats = atLevel, stats.fps >= 0.95 * limit, stats.gpuMilliseconds < 500 / limit {
                // The DirectX 12 renderer's GPU time isn't the whole frame's (0.4 ms at 66 FPS), so it can't show room to spare.
                if let scale = current.resolutionScale {
                    settings.resolutionScale = LaunchSettings.resolutionScales.last { $0 > scale }
                } else if levels, let higher = current.gameGraphics?.higher {
                    settings.gameGraphics = higher; settings.menuOptions = nil
                }
            }
        }
        // Game Mode engages only while the game is fullscreen.
        if current.fullscreen == nil, !current.discordDetection, LaunchResolver.gameGraphicsSettings(game) != nil { settings.fullscreen = true }
        let fps = trying || stepped ? nil : (best == from ? pace : measured[best])
        let steady = mac.lowPowerMode || (fps.map { $0 < steadyThreshold } ?? false)
        if steady, mac.lowPowerMode || !generatesFrames {
            settings.frameLimit = mac.lowPowerMode ? 30 : evenLimit(fps: fps, refreshRate: refreshRate); settings.unlockFPS = false
        } else if !current.unlockFPS {
            settings.frameLimit = fullLimit(current)
        }
        // Retina draws four times the pixels; only a Max or Ultra with room to spare keeps it.
        if !(mac.tier >= .max && mac.memoryGB >= 32) || steady { settings.retina = false }

        return GameSetupAdvice(settings: settings, changes: changes(from: current, to: settings, game: game), trying: trying)
    }

    static func changes(from current: LaunchSettings, to settings: LaunchSettings, game: String) -> [GameSetupAdvice.Change] {
        var changes: [GameSetupAdvice.Change] = []
        let from = setup(of: current, game: game), to = setup(of: settings, game: game)
        if from != to { changes.append(.graphics(from: from, to: to)) }
        if current.frameLimit != settings.frameLimit { changes.append(.frameLimit(from: current.frameLimit, to: settings.frameLimit)) }
        if current.retina != settings.retina { changes.append(.retina(from: current.retina, to: settings.retina)) }
        if current.unlockFPS != settings.unlockFPS { changes.append(.unlock(from: current.unlockFPS, to: settings.unlockFPS)) }
        if let options = current.menuOptions, settings.menuOptions == nil {
            changes.append(.customGraphics(from: options, level: current.gameGraphics, to: settings.gameGraphics))
        } else if current.gameGraphics != settings.gameGraphics {
            changes.append(.gameGraphics(from: current.gameGraphics, to: settings.gameGraphics))
        }
        if current.upscaler != settings.upscaler { changes.append(.upscaler(from: current.upscaler, to: settings.upscaler)) }
        if current.fullscreen != settings.fullscreen { changes.append(.fullscreen(from: current.fullscreen, to: settings.fullscreen)) }
        if current.resolutionScale != settings.resolutionScale { changes.append(.resolution(from: current.resolutionScale, to: settings.resolutionScale)) }
        return changes
    }

    /// A preset's settings. Automatic follows the measured sessions step by step; the others are fixed
    /// targets on the graphics setup in use, or the fastest measured one.
    static func advise(_ preset: OptimizePreset, game: String, current: LaunchSettings, mac: MacProfile, measured: [GraphicsSetup: Double],
        atLevel: LevelStats? = nil, refreshRate: Double? = nil, covered: Bool = false,
        undo: OptimizeUndo? = nil, generatesFrames: Bool = false, paceAt: (LaunchSettings) -> Double? = { _ in nil }) -> GameSetupAdvice {
        guard preset != .automatic else {
            return advise(game: game, current: current, mac: mac, measured: measured, atLevel: atLevel, refreshRate: refreshRate, covered: covered,
                undo: undo, generatesFrames: generatesFrames, paceAt: paceAt)
        }
        var settings = advise(game: game, current: current, mac: mac, measured: measured, atLevel: atLevel, refreshRate: refreshRate,
            goal: .quality, covered: true, generatesFrames: generatesFrames).settings
        let levels = LaunchResolver.gameGraphicsSettings(game).map { $0 != .screenOnly } ?? false
        let (level, scale): (GameGraphicsLevel, Int?) = switch preset {
        case .automatic, .quality: (.high, nil)
        case .balanced: (.medium, levels ? nil : 90)
        case .frameRate: (.low, levels ? 90 : 80)
        case .battery: (.lowest, 80)
        }
        if levels { settings.gameGraphics = level; settings.menuOptions = nil; settings.upscaler = [:] }
        settings.resolutionScale = settings.fullscreen == false ? nil : scale
        if LaunchResolver.supportsUpscaler(game, settings: settings) {
            // Super resolution lightens a picture without blurring the text; Image quality only keeps the player's own.
            switch preset {
            case .frameRate: settings.upscaler = LaunchSettings.balancedUpscaler; settings.resolutionScale = nil
            case .balanced: settings.upscaler = LaunchSettings.qualityUpscaler
            case .quality: settings.upscaler = current.upscaler
            case .automatic, .battery: break
            }
        }
        switch preset {
        case .battery:
            settings.frameLimit = 30; settings.unlockFPS = false; settings.retina = false
        case .balanced, .frameRate:
            // The lower graphics haven't been measured yet, so they aim for the full frame rate.
            settings.unlockFPS = current.unlockFPS && !mac.lowPowerMode
            settings.frameLimit = settings.unlockFPS ? current.frameLimit
                : mac.lowPowerMode ? 30 : preset == .frameRate ? max(fullLimit(current), highestLimit(refreshRate: refreshRate)) : fullLimit(current)
            settings.retina = false
        case .automatic, .quality:
            // Best picture first: a game that ran slow gets the limit it holds evenly.
            if let pace = atLevel?.fps ?? measured[setup(of: settings, game: game)], pace < steadyThreshold, !mac.lowPowerMode, !generatesFrames {
                settings.frameLimit = evenLimit(fps: pace, refreshRate: refreshRate); settings.unlockFPS = false; settings.retina = false
            }
        }
        return GameSetupAdvice(settings: settings, changes: changes(from: current, to: settings, game: game))
    }
}
