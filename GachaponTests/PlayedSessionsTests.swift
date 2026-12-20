// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
@testable import Gachapon

private let header = """
recipe: zzz
recipeVersion: 1
backend: d3dmetal
settings: LaunchSettings(backend: RuntimeManager.RuntimeBackend.d3dmetal, retina: false, frameLimit: Optional(120), directX12: true, compatibilityPatches: true, display: nil, surroundSound: true, unlockFPS: false, unlockTarget: 120, metalHUD: false, discordDetection: false)
dateTime: 2026-12-19T18:45:51+07:00
autopatchos.zenlesszonezero.com:443 allow
"""

@Test func sessionLogHeaderGivesTheSetupAndTimes() throws {
    let end = try Date("2026-12-19T12:21:00Z", strategy: .iso8601)
    let session = try #require(PlayedSessions.parse(header + "\nsession ended: normal\n", end: end))
    #expect(session.game == "zzz" && session.backend == "d3dmetal" && session.directX12 && session.frameLimit == 120)
    #expect(session.start == (try Date("2026-12-19T11:45:51Z", strategy: .iso8601)) && session.end == end)
    // Still running, or ended before it started: not a finished session.
    #expect(PlayedSessions.parse(header, end: end) == nil)
    #expect(PlayedSessions.parse(header + "\nsession ended: normal", end: .distantPast) == nil)
    // The game's own limit, an unlock target, and DirectX 12 only where the game and layer have it.
    let dxmt = header.replacingOccurrences(of: "backend: d3dmetal", with: "backend: dxmt")
        .replacingOccurrences(of: "frameLimit: Optional(120)", with: "frameLimit: nil")
    let own = try #require(PlayedSessions.parse(dxmt + "\nsession ended: normal", end: end))
    #expect(own.frameLimit == nil && !own.directX12)
    let unlocked = header.replacingOccurrences(of: "unlockFPS: false, unlockTarget: 120", with: "unlockFPS: true, unlockTarget: 90")
    #expect(PlayedSessions.parse(unlocked + "\nsession ended: normal", end: end)?.frameLimit == 90)
}

@MainActor @Test func optimizeMeasuresOnlySessionsWithoutASample() async throws {
    let model = AppModel.preview()
    try FileManager.default.createDirectory(at: model.paths.logs, withIntermediateDirectories: true)
    let start = Date.now.addingTimeInterval(-3_600)
    let iso = start.formatted(.iso8601)
    for (name, game) in [("zzz-a.log", "zzz"), ("genshin-b.log", "genshin")] {
        let text = header.replacingOccurrences(of: "recipe: zzz", with: "recipe: \(game)")
            .replacingOccurrences(of: "2026-12-19T18:45:51+07:00", with: iso) + "\nsession ended: normal\n"
        try Data(text.utf8).write(to: model.paths.logs.appendingPathComponent(name))
    }
    let end = try #require(try model.paths.logs.appendingPathComponent("zzz-a.log").resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
    model.record(PerformanceSample(game: "genshin", backend: "d3dmetal", date: end, seconds: 600, fps: 58, gpuMilliseconds: 10))
    let json = Data(#"[{"Layers":[{"Total Session Stats":{"Time Active (sec)":100.0,"Presented Frame Stats":{"Frame Count":4500.0,"On-GPU Walltime Stats":{"Total (ms)":90000.0,"Count":4500.0}}}}]}]"#.utf8)
    let calls = Counter()
    await model.measurePlayedSessions(measure: { _, _ in await calls.increment(); return json })
    #expect(await calls.value == 1)
    let zzz = try #require(model.performanceSamples.first { $0.game == "zzz" })
    #expect(zzz.fps == 45 && zzz.directX12 == true && zzz.frameLimit == 120 && !zzz.capped)
    #expect(model.performanceSamples.map(\.game) == ["genshin", "zzz"] || model.performanceSamples.map(\.game) == ["zzz", "genshin"])
    // Measured now: nothing left to measure.
    await model.measurePlayedSessions(measure: { _, _ in await calls.increment(); return json })
    #expect(await calls.value == 1)
}

@MainActor @Test func measuredSetupsPreferSessionsBelowTheirLimit() throws {
    let model = AppModel.preview()
    let now = Date.now
    model.record(PerformanceSample(game: "genshin", backend: "dxmt", date: now.addingTimeInterval(-300), seconds: 600, fps: 44, gpuMilliseconds: 20, frameLimit: 60))
    model.record(PerformanceSample(game: "genshin", backend: "dxmt", date: now, seconds: 600, fps: 30, gpuMilliseconds: 25, frameLimit: 30))
    model.record(PerformanceSample(game: "genshin", backend: "d3dmetal", date: now, seconds: 600, fps: 30, gpuMilliseconds: 25, frameLimit: 30))
    let measured = model.measuredSetups(for: "genshin")
    #expect(measured[GraphicsSetup(backend: .dxmt, directX12: false)] == 44)
    #expect(measured[GraphicsSetup(backend: .d3dmetal, directX12: false)] == 30)
    // Without a limit, sessions well above 60 ran free; one slow session among capped ones doesn't decide.
    #expect(!PerformanceSample(game: "zzz", backend: "d3dmetal", date: now, seconds: 600, fps: 78, gpuMilliseconds: 5).capped)
    #expect(PerformanceSample(game: "zzz", backend: "d3dmetal", date: now, seconds: 600, fps: 59, gpuMilliseconds: 5).capped)
    for fps in [33.0, 59.4, 59.6, 57.4, 58.4] {
        model.record(PerformanceSample(game: "petitplanet", backend: "d3dmetal", date: now.addingTimeInterval(fps), seconds: 600, fps: fps, gpuMilliseconds: 12, frameLimit: 60))
    }
    let held = try #require(model.measuredSetups(for: "petitplanet")[GraphicsSetup(backend: .d3dmetal, directX12: false)])
    #expect(held > 50)
}

private actor Counter {
    var value = 0
    func increment() { value += 1 }
}
