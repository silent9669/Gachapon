// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Launch
import LauncherCore
import RuntimeManager
import Synchronization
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
    model.record(PerformanceSample(game: "genshin", backend: "d3dmetal", date: end, seconds: 600, fps: 58, gpuMilliseconds: 10, low: 55))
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
    // A session held at 30 only shows the limit, so it can't call the setup slow.
    #expect(measured[GraphicsSetup(backend: .d3dmetal, directX12: false)] == nil)
    // Without a limit, sessions well above 60 ran free; one slow session among capped ones doesn't decide.
    #expect(!PerformanceSample(game: "zzz", backend: "d3dmetal", date: now, seconds: 600, fps: 78, gpuMilliseconds: 5).capped)
    #expect(PerformanceSample(game: "zzz", backend: "d3dmetal", date: now, seconds: 600, fps: 59, gpuMilliseconds: 5).capped)
    for fps in [33.0, 59.4, 59.6, 57.4, 58.4] {
        model.record(PerformanceSample(game: "petitplanet", backend: "d3dmetal", date: now.addingTimeInterval(fps), seconds: 600, fps: fps, gpuMilliseconds: 12, frameLimit: 60))
    }
    let held = try #require(model.measuredSetups(for: "petitplanet")[GraphicsSetup(backend: .d3dmetal, directX12: false)])
    #expect(held > 50)
}

/// Low Power Mode, or an earlier slow spell, sets 30 FPS. Once it's over, sessions held there must not keep the limit.
@MainActor @Test func sessionsHeldAtThirtyDontKeepTheLimit() throws {
    let model = AppModel.preview()
    let now = Date.now, setup = GraphicsSetup(backend: .d3dmetal, directX12: false)
    func play(_ fps: Double, limit: Int, daysAgo: Double, level: String? = nil) {
        model.record(PerformanceSample(game: "genshin", backend: "d3dmetal", date: now.addingTimeInterval(-daysAgo * 86_400), seconds: 600,
            fps: fps, gpuMilliseconds: 10, frameLimit: limit, graphicsLevel: level))
    }
    play(58, limit: 60, daysAgo: 8)
    for day in 1...6 { play(29.9, limit: 30, daysAgo: Double(day)) }
    #expect(model.measuredSetups(for: "genshin")[setup] == 58)
    var settings = LaunchSettings.defaults(for: "genshin"); settings.frameLimit = 30; settings.fullscreen = true; settings.gameGraphics = .lowest
    try model.saveLaunchSettings(settings, for: "genshin")
    let mac = MacProfile(tier: .pro, memoryGB: 36, lowPowerMode: false)
    #expect(model.setupAdvice(for: "genshin", mac: mac).settings.frameLimit == 60)
    // A session below even a 30 FPS limit is slow, whatever the limit.
    play(22, limit: 30, daysAgo: 0)
    #expect(model.measuredSetups(for: "genshin")[setup] == 22)
    // Measurements a month old describe another version of the game.
    let old = AppModel.preview()
    old.record(PerformanceSample(game: "genshin", backend: "d3dmetal", date: now.addingTimeInterval(-40 * 86_400), seconds: 600, fps: 35, gpuMilliseconds: 10, frameLimit: 60))
    #expect(old.measuredSetups(for: "genshin").isEmpty)
}

/// The five ZZZ sessions of 2026-12-17 to 23: a mean of 60 FPS hid that play ran at 36 to 46.
@MainActor @Test func dropsHiddenByTheMeanStillCountAsSlow() throws {
    let model = AppModel.preview(), now = Date.now, dx12 = GraphicsSetup(backend: .d3dmetal, directX12: true)
    let sessions: [(fps: Double, low: Double?)] = [(77.8, 46), (49.7, 36), (74.4, nil), (49.5, 36), (48.1, 36)]
    for (index, session) in sessions.enumerated() {
        model.record(PerformanceSample(game: "zzz", backend: "d3dmetal", date: now.addingTimeInterval(Double(index - 5) * 3_600), seconds: 600,
            fps: session.fps, gpuMilliseconds: 12, directX12: true, frameLimit: 60, low: session.low, direct: index == 0 ? 0.8 : 0.1))
    }
    // One session ran uncovered; the others had an app over the game.
    #expect(model.measuredSetups(for: "zzz")[dx12] == 46)
    #expect(model.coveredByOverlays("zzz") && !model.coveredByOverlays("genshin"))
    // A session measured again with its slow seconds replaces the older sample.
    let count = model.performanceSamples.count
    model.record(PerformanceSample(game: "zzz", backend: "d3dmetal", date: now.addingTimeInterval(-3 * 3_600 + 5), seconds: 600,
        fps: 74.4, gpuMilliseconds: 9, directX12: true, frameLimit: 60, low: 50))
    #expect(model.performanceSamples.count == count)
    #expect(try #require(PlayedSessions.parse(header.replacingOccurrences(of: "discordDetection: false)",
        with: "discordDetection: false, resolutionScale: Optional(80))") + "\nsession ended: normal", end: .distantFuture)).resolutionScale == 80)
}

/// Sessions count for a preset only when they ran with the same in-game choices.
@MainActor @Test func sessionsMatchByTheirGraphicsChoices() {
    let model = AppModel.preview(), now = Date.now
    model.inGameGraphics["zzz"] = InGameGraphics(now: ["10": 2, "15": 3], own: ["10": 2, "15": 3])
    func play(_ low: Double, _ graphics: [String: Int]?, minutesAgo: Double, direct: Double = 1) {
        model.record(PerformanceSample(game: "zzz", backend: "d3dmetal", date: now.addingTimeInterval(-minutesAgo * 60), seconds: 600, fps: 70, gpuMilliseconds: 10,
            directX12: true, frameLimit: 120, low: low, direct: direct, graphics: graphics))
    }
    var settings = LaunchSettings.defaults(for: "zzz")
    play(46, ["10": 2, "15": 3], minutesAgo: 90)
    play(34, ["10": 2, "15": 3], minutesAgo: 60, direct: 0)
    play(58, ["10": 1, "15": 2], minutesAgo: 30)
    #expect(model.measured(for: "zzz", settings: settings)?.fps == 46)
    // Medium leaves the two entries as in the third session, whoever set them then.
    settings.gameGraphics = .medium
    #expect(model.measured(for: "zzz", settings: settings)?.fps == 58)
    settings.gameGraphics = .low
    #expect(model.measured(for: "zzz", settings: settings) == nil)
    settings.gameGraphics = nil; settings.inGameOptions = ["10": 1, "15": 2]
    #expect(model.measured(for: "zzz", settings: settings)?.fps == 58)
}

/// Generated frames and another engine say nothing about how fast a setup renders on Rosetta.
@MainActor @Test func generatedFramesAndOtherEnginesStayApart() {
    let model = AppModel.preview(), now = Date.now
    func play(_ low: Double, _ generation: Int?, backend: String = "d3dmetal", minutesAgo: Double) {
        var graphics = ["10": 2]; graphics["22006"] = generation
        model.record(PerformanceSample(game: "zzz", backend: backend, date: now.addingTimeInterval(-minutesAgo * 60), seconds: 600, fps: 110, gpuMilliseconds: 10,
            directX12: true, frameLimit: 120, low: low, direct: 1, graphics: graphics))
    }
    play(90, 2, minutesAgo: 90)
    #expect(model.measuredSetups(for: "zzz")[GraphicsSetup(backend: .d3dmetal, directX12: true)] == 90)
    play(50, nil, minutesAgo: 60)
    play(70, 0, backend: "crossarch", minutesAgo: 30)
    #expect(model.measuredSetups(for: "zzz")[GraphicsSetup(backend: .d3dmetal, directX12: true)] == 50)
    var settings = LaunchSettings.defaults(for: "zzz")
    model.inGameGraphics["zzz"] = InGameGraphics(now: ["10": 2, "22006": 2], own: ["10": 2, "22006": 2])
    #expect(model.measured(for: "zzz", settings: settings)?.fps == 90)
    model.inGameGraphics["zzz"] = InGameGraphics(now: ["10": 2, "22006": 0], own: ["10": 2, "22006": 0])
    #expect(model.measured(for: "zzz", settings: settings)?.fps == 50)
    settings.engine = .crossArch
    #expect(model.measured(for: "zzz", settings: settings)?.fps == 70)
}

private actor Counter {
    var value = 0
    func increment() { value += 1 }
}

/// `metalperftrace`: overlapping collections break each other, and the first one fails.
private final class TraceTool: ProcessRunner {
    let state = Mutex((running: 0, overlapped: false, collections: 0))
    func run(_ executable: URL, arguments: [String], environment: [String: String], currentDirectory: URL?) async throws -> ProcessResult {
        guard arguments.first == "collect", let folder = arguments.last else {
            return ProcessResult(exitCode: 0, stdout: Data("[]".utf8), stderr: Data())
        }
        let first = state.withLock { state in
            state.overlapped = state.overlapped || state.running > 0
            state.running += 1; state.collections += 1
            return state.collections == 1
        }
        await Task.yield()
        if !first {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try Data().write(to: URL(fileURLWithPath: folder).appendingPathComponent("trace.atrc"))
        }
        state.withLock { $0.running -= 1 }
        return ProcessResult(exitCode: first ? 1 : 0, stdout: Data(), stderr: Data())
    }
}

@Test func measurementsWaitForEachOtherAndRetryOnce() async {
    let tool = TraceTool(), end = Date.now
    async let first = GamePerformance.measure(start: end.addingTimeInterval(-100), end: end, runner: tool)
    async let second = GamePerformance.measure(start: end.addingTimeInterval(-300), end: end.addingTimeInterval(-200), runner: tool)
    let results = await [first, second]
    #expect(results == [Data("[]".utf8), Data("[]".utf8)])
    #expect(tool.state.withLock { !$0.overlapped && $0.collections == 3 })
}

@MainActor @Test func nothingIsMeasuredWhileAGameRuns() async throws {
    let model = AppModel.preview()
    try FileManager.default.createDirectory(at: model.paths.logs, withIntermediateDirectories: true)
    let text = header.replacingOccurrences(of: "2026-12-19T18:45:51+07:00", with: Date.now.addingTimeInterval(-3_600).formatted(.iso8601))
    try Data((text + "\nsession ended: normal\n").utf8).write(to: model.paths.logs.appendingPathComponent("zzz-a.log"))
    let calls = Counter()
    model.liveLaunchGames.insert("genshin")
    await model.measurePlayedSessions(measure: { _, _ in await calls.increment(); return nil })
    #expect(await calls.value == 0)
    // The session is still waiting once the game quits.
    model.liveLaunchGames.remove("genshin")
    await model.measurePlayedSessions(measure: { _, _ in await calls.increment(); return nil })
    #expect(await calls.value == 1)
}

/// Optimize waits for this task, so its advice includes a session measured since the start.
@MainActor @Test func missedSessionsAreMeasuredAtTheStart() async throws {
    let model = AppModel.preview()
    try FileManager.default.createDirectory(at: model.paths.logs, withIntermediateDirectories: true)
    let text = header.replacingOccurrences(of: "2026-12-19T18:45:51+07:00", with: Date.now.addingTimeInterval(-3_600).formatted(.iso8601))
    try Data((text + "\nsession ended: normal\n").utf8).write(to: model.paths.logs.appendingPathComponent("zzz-a.log"))
    let json = Data(#"[{"Layers":[{"Total Session Stats":{"Time Active (sec)":100.0,"Presented Frame Stats":{"Frame Count":4500.0,"On-GPU Walltime Stats":{"Total (ms)":90000.0,"Count":4500.0}}}}]}]"#.utf8)
    model.measureMissedSessions { _, _ in json }
    await model.missedSessionsTask?.value
    #expect(model.performanceSamples.map(\.game) == ["zzz"])
}
