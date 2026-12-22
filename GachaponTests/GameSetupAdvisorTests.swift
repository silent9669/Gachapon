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
        let ranked = GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [d3d: 32, dx12: 44, dxmt: 40])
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
        #expect(paced.settings.gameGraphics == .lowest && paced.settings.frameLimit == 30)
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
        // ZZZ has no in-game graphics Gachapon can set.
        #expect(GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [dx12: 30]).settings.gameGraphics == nil)
    }

    /// Slow at the lowest level: the headroom a 30 FPS limit leaves the GPU isn't a reason to raise the graphics.
    @Test func aThirtyLimitDoesntRaiseGraphics() {
        var current = LaunchSettings.defaults(for: "genshin"); current.fullscreen = true; current.gameGraphics = .lowest; current.frameLimit = 30
        let advice = GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [d3d: 44, dxmt: 40], atLevel: .init(fps: 44, gpuMilliseconds: 10))
        #expect(advice.changes.isEmpty)
    }

    /// 40 FPS holds each frame for three refreshes at 120 Hz, as even as 30 and smoother.
    @Test func a120HzDisplayPacesAtForty() {
        var current = LaunchSettings.defaults(for: "petitplanet"); current.fullscreen = true
        func limit(_ fps: Double, _ refresh: Double?) -> Int? {
            GameSetupAdvisor.advise(game: "petitplanet", current: current, mac: pro, measured: [d3d: fps, dxmt: fps - 5], refreshRate: refresh).settings.frameLimit
        }
        #expect(limit(47, 120) == 40)
        #expect(limit(47, 60) == 30)
        #expect(limit(47, nil) == 30)
        #expect(limit(41, 120) == 30)
        #expect(limit(55, 120) == 60)
        var battery = pro; battery.lowPowerMode = true
        #expect(GameSetupAdvisor.advise(game: "petitplanet", current: current, mac: battery, measured: [d3d: 47], refreshRate: 120).settings.frameLimit == 30)
    }
}
