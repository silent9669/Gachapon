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
        var current = LaunchSettings.defaults(for: "zzz"); current.directX12 = false; current.frameLimit = 60
        let untested = GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [:])
        #expect(untested.settings.backend == .d3dmetal && untested.settings.directX12)
        #expect(untested.settings.frameLimit == 60)
        #expect(untested.changes == [.graphics(from: d3d, to: dx12)])
        // With only the slow setup measured, ranking isn't possible; pacing still is.
        let slow = GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [d3d: 32])
        #expect(slow.settings.directX12 && slow.settings.frameLimit == 60)
        let ranked = GameSetupAdvisor.advise(game: "zzz", current: current, mac: pro, measured: [d3d: 32, dx12: 44])
        #expect(ranked.settings.directX12 && ranked.settings.frameLimit == 30)
        #expect(ranked.changes == [.graphics(from: d3d, to: dx12), .frameLimit(from: 60, to: 30)])
    }

    @Test func fastestMeasuredSetupWinsAndFastMacsKeepSixty() {
        let current = LaunchSettings.defaults(for: "genshin")
        let advice = GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [d3d: 52, dxmt: 58])
        #expect(advice.settings.backend == .dxmt && advice.settings.frameLimit == 60)
        #expect(GameSetupAdvisor.setups(for: "genshin") == [d3d, dxmt])
        #expect(GameSetupAdvisor.advise(game: "genshin", current: current, mac: pro, measured: [d3d: 59]).changes.isEmpty)
    }

    @Test func retinaStaysOnlyOnRoomyMaxMacsAndLowPowerPacesAtThirty() {
        var current = LaunchSettings.defaults(for: "starrail"); current.retina = true
        #expect(GameSetupAdvisor.advise(game: "starrail", current: current, mac: pro, measured: [:]).settings.retina == false)
        let max = MacProfile(tier: .max, memoryGB: 64, lowPowerMode: false)
        #expect(GameSetupAdvisor.advise(game: "starrail", current: current, mac: max, measured: [:]).settings.retina)
        current.unlockFPS = true; current.frameLimit = 120
        let battery = GameSetupAdvisor.advise(game: "starrail", current: current, mac: MacProfile(tier: .max, memoryGB: 64, lowPowerMode: true), measured: [:])
        #expect(battery.settings.frameLimit == 30 && !battery.settings.unlockFPS && !battery.settings.retina)
        // An unlock the Mac sustains keeps its limit.
        #expect(GameSetupAdvisor.advise(game: "starrail", current: current, mac: max, measured: [:]).settings.frameLimit == 120)
    }
}
