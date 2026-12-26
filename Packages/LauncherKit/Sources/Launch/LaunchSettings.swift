// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore
import RuntimeManager

public struct LaunchSettings: Codable, Equatable, Sendable {
    public var backend: RuntimeBackend
    public var retina: Bool
    public var frameLimit: Int?
    public var directX12: Bool
    public var compatibilityPatches: Bool
    public var display: DisplayChoice?
    public var surroundSound: Bool
    public var unlockFPS: Bool
    public var unlockTarget: Int
    /// Apple's Metal performance overlay (MTL_HUD_ENABLED). Off unless the player turns it on.
    public var metalHUD: Bool
    /// Runs the game from a helper Discord detects as the verified game (quests count), without Game Mode. Off by default.
    public var discordDetection: Bool
    /// The game's own graphics quality, set at each launch; nil keeps (or restores) the game's own.
    public var gameGraphics: GameGraphicsLevel?
    /// The game's own fullscreen mode, set at each launch; nil keeps (or restores) the game's own.
    public var fullscreen: Bool?
    /// The share of the display's resolution, in percent, the game renders at in fullscreen; nil keeps the game's own.
    public var resolutionScale: Int?
    /// Single choices in ZZZ's own graphics menu (`ZenlessGraphics.Entry` to option index), on top of `gameGraphics`.
    public var inGameOptions: [String: Int]?

    /// The player's choice; `engine(for:)` is what a launch uses.
    public var engine = GameEngine.rosetta

    /// CrossArch and FEX run only with D3DMetal, and only a game that offers them.
    public func engine(for game: String) -> GameEngine { backend == .d3dmetal && CrossArch.offered(to: game) ? engine : .rosetta }

    /// What measured sessions record as the in-game graphics: single choices aren't one of the levels.
    public var graphicsLabel: String? { inGameOptions == nil ? gameGraphics?.rawValue : "custom" }

    public static let resolutionScales = [90, 80, 70, 60]
    public static let frameLimits = [30, 40, 60, 90, 120]

    public init(backend: RuntimeBackend, retina: Bool, frameLimit: Int?, directX12: Bool, compatibilityPatches: Bool, display: DisplayChoice? = nil,
        unlockFPS: Bool = false, unlockTarget: Int = 120, surroundSound: Bool = false, metalHUD: Bool = false, discordDetection: Bool = false) {
        self.backend = backend; self.retina = retina; self.frameLimit = frameLimit
        self.directX12 = directX12; self.compatibilityPatches = compatibilityPatches; self.display = display
        self.unlockFPS = unlockFPS; self.unlockTarget = unlockTarget; self.surroundSound = surroundSound; self.metalHUD = metalHUD
        self.discordDetection = discordDetection
    }

    public static func defaults(for game: String) -> Self {
        Self(backend: .d3dmetal, retina: false, frameLimit: GameDefinition.find(game)?.family == .zzz ? nil : 60,
            directX12: GameDefinition.find(game)?.family == .zzz, compatibilityPatches: true)
    }

    private enum CodingKeys: CodingKey { case backend, retina, frameLimit, directX12, compatibilityPatches, display, unlockFPS, unlockTarget, surroundSound, metalHUD, discordDetection, gameGraphics, fullscreen, resolutionScale, inGameOptions, engine }
    // The store supplies the game so absent fields get that game's defaults.
    // A standalone decoder uses the shared defaults (60 FPS, DirectX 12 off).
    static let gameKey = CodingUserInfoKey(rawValue: "Gachapon.launchSettings.game")!
    public init(from decoder: any Decoder) throws {
        let defaults = Self.defaults(for: decoder.userInfo[Self.gameKey] as? String ?? "")
        let c = try decoder.container(keyedBy: CodingKeys.self)
        backend = try c.decodeIfPresent(RuntimeBackend.self, forKey: .backend) ?? defaults.backend
        retina = try c.decodeIfPresent(Bool.self, forKey: .retina) ?? defaults.retina
        frameLimit = c.contains(.frameLimit) ? try c.decodeIfPresent(Int.self, forKey: .frameLimit) : defaults.frameLimit
        directX12 = try c.decodeIfPresent(Bool.self, forKey: .directX12) ?? defaults.directX12
        compatibilityPatches = try c.decodeIfPresent(Bool.self, forKey: .compatibilityPatches) ?? defaults.compatibilityPatches
        display = try c.decodeIfPresent(DisplayChoice.self, forKey: .display)
        surroundSound = try c.decodeIfPresent(Bool.self, forKey: .surroundSound) ?? false
        unlockFPS = try c.decodeIfPresent(Bool.self, forKey: .unlockFPS) ?? defaults.unlockFPS
        unlockTarget = try c.decodeIfPresent(Int.self, forKey: .unlockTarget) ?? defaults.unlockTarget
        metalHUD = try c.decodeIfPresent(Bool.self, forKey: .metalHUD) ?? false
        discordDetection = try c.decodeIfPresent(Bool.self, forKey: .discordDetection) ?? false
        gameGraphics = try c.decodeIfPresent(GameGraphicsLevel.self, forKey: .gameGraphics)
        fullscreen = try c.decodeIfPresent(Bool.self, forKey: .fullscreen)
        resolutionScale = try c.decodeIfPresent(Int.self, forKey: .resolutionScale)
        inGameOptions = try c.decodeIfPresent([String: Int].self, forKey: .inGameOptions)
        engine = try c.decodeIfPresent(GameEngine.self, forKey: .engine) ?? .rosetta
        try validate(for: decoder.userInfo[Self.gameKey] as? String)
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(backend, forKey: .backend); try c.encode(retina, forKey: .retina)
        // Explicit null means Off; an absent key means use the game's default.
        try c.encode(frameLimit, forKey: .frameLimit)
        try c.encode(directX12, forKey: .directX12); try c.encode(compatibilityPatches, forKey: .compatibilityPatches)
        try c.encodeIfPresent(display, forKey: .display)
        try c.encode(surroundSound, forKey: .surroundSound)
        try c.encode(unlockFPS, forKey: .unlockFPS); try c.encode(unlockTarget, forKey: .unlockTarget)
        try c.encode(metalHUD, forKey: .metalHUD)
        try c.encode(discordDetection, forKey: .discordDetection)
        try c.encodeIfPresent(gameGraphics, forKey: .gameGraphics)
        try c.encodeIfPresent(fullscreen, forKey: .fullscreen)
        try c.encodeIfPresent(resolutionScale, forKey: .resolutionScale)
        try c.encodeIfPresent(inGameOptions, forKey: .inGameOptions)
        try c.encode(engine, forKey: .engine)
    }

    public func validate(for game: String? = nil) throws {
        try display?.validate()
        if let frameLimit, !Self.frameLimits.contains(frameLimit) {
            throw LauncherError.io("Frame limit must be Off, 30, 40, 60, 90 or 120")
        }
        if let resolutionScale, !Self.resolutionScales.contains(resolutionScale) {
            throw LauncherError.io("Resolution must be the game's own, 90, 80, 70 or 60 percent")
        }
        for (key, value) in inGameOptions ?? [:] {
            let kinds = game.flatMap(LaunchResolver.gameGraphicsSettings).map { [$0] } ?? [.zenless, .genshin, .starRail]
            guard kinds.contains(where: { InGameGraphics.options(key, settings: $0).contains(value) }) else {
                throw LauncherError.io("Unknown in-game graphics option")
            }
        }
        guard (61...360).contains(unlockTarget) else { throw LauncherError.io("Unlock target must be between 61 and 360") }
        if let game, GameDefinition.find(game)?.family == .starrail, unlockTarget != 120 {
            throw LauncherError.io("Star Rail unlock target must be 120")
        }
    }
}
