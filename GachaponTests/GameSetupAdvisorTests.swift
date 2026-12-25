// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Launch
import RuntimeManager
import Testing
@testable import Gachapon

private let pro = MacProfile(tier: .pro, memoryGB: 36, lowPowerMode: false)
private let dx12 = GraphicsSetup(backend: .d3dmetal, directX12: true)
private let d3d = GraphicsSetup(backend: .d3dmetal, directX12: false)
private let dxmt = GraphicsSetup(backend: .dxmt, directX12: false)

@Suite struct GameSetupAdvisorTests {
    /// The setup measured on 2026-12-14: ZZZ on D3DMetal DirectX 11 at 60 FPS ran 23–38 FPS.
    @Test func zzzWithoutMeasurementsMovesToDirectX12AndAnEvenFrameLimitWhenSlow() {
        var current = LaunchSettings.defaults(for: "zzz"); current.fullscreen = true; current.directX12 = false; current.frameLimit = 60
        let untested = GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [:])
        #expect(untested.settings.backend == .d3dmetal && untested.settings.directX12)
        #expect(untested.settings.frameLimit == 60)
        #expect(untested.changes == [.graphics(from: d3d, to: dx12)])
        // With only the slow setup measured, ranking isn't possible; pacing still is.
        let slow = GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [d3d: 32])
        #expect(slow.settings.directX12 && slow.settings.frameLimit == 60)
        #expect(slow.trying)
        // Both D3DMetal paths are slow: DXMT is tried next.
        let next = GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [d3d: 32, dx12: 44])
        #expect(next.settings.backend == .dxmt && next.trying && next.settings.frameLimit == 60)
        let ranked = GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [d3d: 32, dx12: 44, dxmt: 40], goal: .quality)
        #expect(ranked.settings.directX12 && ranked.settings.frameLimit == 30 && !ranked.trying)
        #expect(ranked.changes == [.graphics(from: d3d, to: dx12), .frameLimit(from: 60, to: 30)])
    }

    @Test func fastestMeasuredSetupWinsAndFastMacsKeepSixty() {
        var current = LaunchSettings.defaults(for: "genshin"); current.fullscreen = true
        let advice = GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [d3d: 52, dxmt: 58])
        #expect(advice.settings.backend == .dxmt && advice.settings.frameLimit == 60)
        #expect(GameSetupAdvisor.setups(for: "genshin") == [d3d, dxmt])
        #expect(GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [d3d: 59]).changes.isEmpty)
    }

    @Test func aMeasuredSetupThatPlaysWellStaysAndSmallDifferencesDontSwitch() {
        var current = LaunchSettings.defaults(for: "genshin"); current.fullscreen = true; current.backend = .dxmt
        #expect(GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [dxmt: 57]).changes.isEmpty)
        #expect(GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [dxmt: 56, d3d: 57.5]).changes.isEmpty)
        #expect(GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [dxmt: 51, d3d: 57.5]).settings.backend == .d3dmetal)
    }

    @Test func retinaStaysOnlyOnRoomyMaxMacsAndLowPowerPacesAtThirty() {
        var current = LaunchSettings.defaults(for: "starrail"); current.fullscreen = true; current.retina = true
        #expect(GameSetupAdvisor.advise(game: "starrail", current: current, mac: pro, measured: [:]).settings.retina == false)
        let max = MacProfile(tier: .max, memoryGB: 64, lowPowerMode: false)
        #expect(GameSetupAdvisor.advise(game: "starrail", current: current, mac: max, measured: [:]).settings.retina)
        current.unlockFPS = true; current.frameLimit = 120
        let battery = GameSetupAdvisor.advise(game: "starrail", current: current, mac: MacProfile(tier: .max, memoryGB: 64, lowPowerMode: true), measured: [:])
        #expect(battery.settings.frameLimit == 30 && !battery.settings.unlockFPS && !battery.settings.retina)
        // An unlock the Mac sustains keeps its limit.
        #expect(GameSetupAdvisor.advise(game: "starrail", current: current, mac: max, measured: [:]).settings.frameLimit == 120)
    }

    @Test func inGameGraphicsStepDownBeforeThirtyAndUpOnlyWithRoomToSpare() {
        var current = LaunchSettings.defaults(for: "genshin"); current.fullscreen = true
        // Slow on the game's own settings: Gachapon takes them over at a lower level, without a 30 FPS limit yet.
        let first = GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [d3d: 36, dxmt: 30])
        #expect(first.settings.gameGraphics == .low && first.settings.frameLimit == 60 && first.settings.backend == .d3dmetal)
        current.gameGraphics = .low
        let slower = GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [d3d: 36, dxmt: 30],
            atLevel: .init(fps: 44, gpuMilliseconds: 20))
        #expect(slower.settings.gameGraphics == .lowest && slower.settings.frameLimit == 60)
        current.gameGraphics = .lowest
        let paced = GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [d3d: 36, dxmt: 30],
            atLevel: .init(fps: 44, gpuMilliseconds: 20))
        // The resolution comes down before the limit does; then an even limit is all that's left.
        #expect(paced.settings.gameGraphics == .lowest && paced.settings.resolutionScale == 80 && paced.settings.frameLimit == 60)
        current.resolutionScale = 70
        let last = GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [d3d: 36, dxmt: 30],
            atLevel: .init(fps: 41, gpuMilliseconds: 20))
        #expect(last.settings.resolutionScale == 70 && last.settings.frameLimit == 30)
        current.resolutionScale = nil
        current.gameGraphics = .medium
        let roomy = GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [d3d: 59, dxmt: 50],
            atLevel: .init(fps: 59.5, gpuMilliseconds: 6))
        #expect(roomy.settings.gameGraphics == .high && roomy.changes == [.gameGraphics(from: .medium, to: .high)])
        let busy = GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [d3d: 59, dxmt: 50],
            atLevel: .init(fps: 59.5, gpuMilliseconds: 12))
        #expect(busy.changes.isEmpty)
    }

    @Test func fullscreenComesOnForGameModeUnlessDiscordQuestsRun() {
        var current = LaunchSettings.defaults(for: "zzz")
        #expect(GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [:]).settings.fullscreen == true)
        current.discordDetection = true
        #expect(GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [:]).settings.fullscreen == nil)
        // Petit Planet has no in-game graphics Gachapon can set; ZZZ steps down like the others.
        #expect(GameSetupAdvisor.advise(game: "petitplanet", current: .defaults(for: "petitplanet"), mac: pro, measured: [d3d: 30, dxmt: 30]).settings.gameGraphics == nil)
        #expect(GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [dx12: 45, d3d: 30, dxmt: 30]).settings.gameGraphics == .medium)
    }

    /// Slow at the lowest level: the headroom a 30 FPS limit leaves the GPU isn't a reason to raise the graphics.
    @Test func aThirtyLimitDoesntRaiseGraphics() {
        var current = LaunchSettings.defaults(for: "genshin"); current.fullscreen = true; current.gameGraphics = .lowest; current.frameLimit = 30
        let advice = GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [d3d: 44, dxmt: 40], atLevel: .init(fps: 44, gpuMilliseconds: 10), goal: .quality)
        #expect(advice.changes.isEmpty)
    }

    /// 40 FPS holds each frame for three refreshes at 120 Hz, as even as 30 and smoother.
    @Test func a120HzDisplayPacesAtForty() {
        var current = LaunchSettings.defaults(for: "petitplanet"); current.fullscreen = true
        func limit(_ fps: Double, _ refresh: Double?) -> Int? {
            GameSetupAdvisor.advise(game: "petitplanet", current: current, mac: pro, measured: [d3d: fps, dxmt: fps - 5], refreshRate: refresh, goal: .quality).settings.frameLimit
        }
        #expect(limit(47, 120) == 40)
        #expect(limit(47, 60) == 30)
        #expect(limit(47, nil) == 30)
        #expect(limit(41, 120) == 30)
        #expect(limit(55, 120) == 60)
        var battery = pro; battery.lowPowerMode = true
        #expect(GameSetupAdvisor.advise(game: "petitplanet", current: current, mac: battery, measured: [d3d: 47], refreshRate: 120).settings.frameLimit == 30)
    }

    /// A game without graphics Gachapon can set lowers its resolution.
    @Test func resolutionFollowsTheMeasuredPaceAndTheGoal() {
        var current = LaunchSettings.defaults(for: "petitplanet"); current.fullscreen = true; current.frameLimit = 60
        let measured = [d3d: 36.0, dxmt: 30]
        let faster = GameSetupAdvisor.advise(game: "petitplanet", current: current, mac: pro, measured: measured, refreshRate: 120)
        #expect(faster.changes == [.resolution(from: nil, to: 80)])
        var reverted = faster.settings; faster.changes[0].revert(&reverted)
        #expect(reverted == current)
        let sharper = GameSetupAdvisor.advise(game: "petitplanet", current: current, mac: pro, measured: measured, refreshRate: 120, goal: .quality)
        #expect(sharper.changes == [.frameLimit(from: 60, to: 30)])
        // Not measured at the new resolution yet: nothing more changes.
        current.resolutionScale = 80
        #expect(GameSetupAdvisor.advise(game: "petitplanet", current: current, mac: pro, measured: measured).changes.isEmpty)
        #expect(GameSetupAdvisor.advise(game: "petitplanet", current: current, mac: pro, measured: measured, atLevel: .init(fps: 59, gpuMilliseconds: 6)).settings.resolutionScale == 90)
        #expect(GameSetupAdvisor.advise(game: "petitplanet", current: current, mac: pro, measured: measured, atLevel: .init(fps: 59, gpuMilliseconds: 12)).changes.isEmpty)
        // A window has its own size.
        current.resolutionScale = nil; current.fullscreen = false
        #expect(GameSetupAdvisor.advise(game: "petitplanet", current: current, mac: pro, measured: measured).settings.resolutionScale == nil)
    }

    /// Slow sessions with another app's window over the game don't send the player to an unmeasured setup.
    @Test func coveredSessionsKeepTheSetup() {
        var current = LaunchSettings.defaults(for: "zzz"); current.fullscreen = true; current.frameLimit = 60
        #expect(GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [dx12: 36]).trying)
        let covered = GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [dx12: 36], covered: true)
        #expect(!covered.trying && covered.changes == [.gameGraphics(from: nil, to: .low)])
    }

    /// A simpler picture that ran no faster comes back, and isn't tried a second time.
    @Test func aSimplerPictureThatDoesntHelpIsUndone() {
        var before = LaunchSettings.defaults(for: "zzz"); before.fullscreen = true; before.frameLimit = 60; before.inGameOptions = ["10": 2]
        var current = before; current.inGameOptions = nil; current.gameGraphics = .medium
        let measured = [dx12: 46.0, d3d: 30, dxmt: 30]
        let undo = OptimizeUndo(previous: before, applied: current, pace: 46)
        func advise(_ settings: LaunchSettings, _ fps: Double, undo: OptimizeUndo? = nil, paceAt: (LaunchSettings) -> Double? = { _ in nil }) -> GameSetupAdvice {
            GameSetupAdvisor.advise(game: "zzz", current: settings, mac: pro, measured: measured, atLevel: .init(fps: fps, gpuMilliseconds: 5), refreshRate: 120, undo: undo, paceAt: paceAt)
        }
        let back = advise(current, 47, undo: undo)
        #expect(back.settings.inGameOptions == ["10": 2] && back.settings.gameGraphics == nil && back.settings.frameLimit == 40)
        // It did help: the graphics keep going down.
        #expect(advise(current, 49.5, undo: undo).settings.gameGraphics == .low)
        // Back on the better picture, the measured medium sessions say another try is pointless.
        let stay = advise(before, 46) { $0.gameGraphics == .medium ? 47 : nil }
        #expect(stay.settings.inGameOptions == ["10": 2] && stay.settings.gameGraphics == nil && stay.settings.frameLimit == 40)
        #expect(!GameSetupAdvisor.hasBetterPicture(current, than: before) && GameSetupAdvisor.hasBetterPicture(before, than: current))
    }

    /// At the lowest graphics, super resolution comes before a lower resolution, and a level change keeps it.
    @Test func superResolutionComesBeforeALowerResolution() {
        var current = LaunchSettings.defaults(for: "zzz"); current.fullscreen = true; current.gameGraphics = .lowest
        func advise() -> LaunchSettings {
            GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [dx12: 40, d3d: 30, dxmt: 30], atLevel: .init(fps: 40, gpuMilliseconds: 5)).settings
        }
        let first = advise()
        #expect(first.upscaler == LaunchSettings.balancedUpscaler && first.resolutionScale == nil && first.frameLimit == 60)
        current = first
        #expect(advise().resolutionScale == 80 && advise().upscaler == LaunchSettings.balancedUpscaler)
        current.gameGraphics = .medium
        #expect(advise().gameGraphics == .low && advise().upscaler == LaunchSettings.balancedUpscaler)
        // Sessions from before super resolution was read count as having it off.
        #expect(AppModel.withoutIdleUpscaler(["10": 1, "22004": 0, "22005": 2]) == ["10": 1])
        #expect(AppModel.withoutIdleUpscaler(["10": 1, "22004": 2, "22005": 2]) == ["10": 1, "22004": 2, "22005": 2])
    }

    /// ZZZ on DirectX 12 once reported 0.4 ms of GPU time at 66 FPS.
    @Test func directX12GPUTimeNeverRaisesTheGraphics() {
        var current = LaunchSettings.defaults(for: "zzz"); current.fullscreen = true; current.frameLimit = 60; current.gameGraphics = .medium
        #expect(GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [dx12: 59], atLevel: .init(fps: 59.5, gpuMilliseconds: 0.4)).changes.isEmpty)
        current.directX12 = false
        #expect(GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [d3d: 59], atLevel: .init(fps: 59.5, gpuMilliseconds: 4)).settings.gameGraphics == .high)
    }

    /// ZZZ with FSR frame generation on 2026-12-25: 85 FPS on average, 33 in its slowest tenth. The limit
    /// counts generated frames, so 30 would leave about 15 rendered ones.
    @Test func generatedFramesNeverGetALimitUnder60() {
        var current = LaunchSettings.defaults(for: "zzz"); current.fullscreen = true; current.frameLimit = 120
        current.gameGraphics = .high; current.inGameOptions = LaunchSettings.qualityUpscaler
        func limit(_ preset: OptimizePreset, generatesFrames: Bool, mac: MacProfile? = nil) -> Int? {
            GameSetupAdvisor.advise(preset, game: "zzz", current: current, mac: mac ?? pro, measured: [dx12: 33, d3d: 30, dxmt: 30],
                atLevel: .init(fps: 33, gpuMilliseconds: 9.4), refreshRate: 120, generatesFrames: generatesFrames).settings.frameLimit
        }
        #expect(limit(.quality, generatesFrames: true) == 120 && limit(.quality, generatesFrames: false) == 30)
        current.gameGraphics = .lowest; current.resolutionScale = 70
        #expect(limit(.automatic, generatesFrames: true) == 120 && limit(.automatic, generatesFrames: false) == 30)
        // Battery asks for the low limit.
        #expect(limit(.battery, generatesFrames: true) == 30)
    }

    @Test func presetsAreFixedTargetsThatFitEachGame() {
        var current = LaunchSettings.defaults(for: "zzz"); current.fullscreen = true; current.frameLimit = 120; current.inGameOptions = ["10": 1]
        func preset(_ preset: OptimizePreset, _ game: String = "zzz") -> GameSetupAdvice {
            GameSetupAdvisor.advise(preset, game: game, current: current, mac: pro, measured: [dx12: 46, d3d: 30], refreshRate: 120)
        }
        // A limit the player raised stays in every preset but Battery and a slow game's even limit.
        #expect(GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [dx12: 75]).settings.frameLimit == 120)
        #expect(GameSetupAdvisor.advise(.quality, game: "zzz", current: current, mac: pro, measured: [dx12: 75]).settings.frameLimit == 120)
        let faster = preset(.frameRate)
        #expect(faster.settings.gameGraphics == .low && faster.settings.resolutionScale == nil && faster.settings.frameLimit == 120)
        #expect(faster.settings.directX12 && faster.settings.inGameOptions == LaunchSettings.balancedUpscaler && !faster.trying)
        #expect(faster.changes == [.customGraphics(from: ["10": 1], level: nil, to: .low), .upscaler(from: [:], to: LaunchSettings.balancedUpscaler)])
        var reverted = faster.settings
        for change in faster.changes { change.revert(&reverted) }
        #expect(reverted == current)
        // One change can stay without the other.
        var kept = faster.settings; faster.changes[0].revert(&kept)
        #expect(kept.inGameOptions == ["10": 1, "22004": 2, "22005": 2])
        // Super resolution needs the DirectX 12 renderer; without it the resolution drops.
        current.directX12 = false
        let old = GameSetupAdvisor.advise(.frameRate, game: "zzz", current: current, mac: pro, measured: [d3d: 46])
        #expect(old.settings.upscaler.isEmpty && old.settings.resolutionScale == 90)
        current.directX12 = true
        #expect(preset(.balanced).settings.gameGraphics == .medium && preset(.balanced).settings.frameLimit == 120)
        #expect(preset(.balanced).settings.upscaler == LaunchSettings.qualityUpscaler && preset(.quality).settings.upscaler.isEmpty)
        current.upscaler = LaunchSettings.balancedUpscaler
        #expect(preset(.quality).settings.upscaler == LaunchSettings.balancedUpscaler)
        // Frame rate aims for what the display shows.
        current.frameLimit = 60
        #expect(preset(.frameRate).settings.frameLimit == 120)
        #expect(GameSetupAdvisor.advise(.frameRate, game: "zzz", current: current, mac: pro, measured: [:], refreshRate: 60).settings.frameLimit == 60)
        #expect(GameSetupAdvisor.highestLimit(refreshRate: 144) == 60 && GameSetupAdvisor.highestLimit(refreshRate: nil) == 60)
        #expect(preset(.quality).settings.gameGraphics == .high && preset(.quality).settings.frameLimit == 40)
        #expect(preset(.battery).settings.gameGraphics == .lowest && preset(.battery).settings.frameLimit == 30)
        // Petit Planet's own graphics can't be set, so its presets work through the resolution.
        current = .defaults(for: "petitplanet"); current.fullscreen = true
        #expect(preset(.frameRate, "petitplanet").settings.gameGraphics == nil && preset(.frameRate, "petitplanet").settings.resolutionScale == 80)
        #expect(preset(.balanced, "petitplanet").changes == [.resolution(from: nil, to: 90)])
    }
}
