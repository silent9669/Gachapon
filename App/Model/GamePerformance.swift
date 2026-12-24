// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore
import RuntimeManager

/// One measured play session, read from macOS's always-on Metal performance record.
struct PerformanceSample: Codable, Equatable, Sendable {
    let game: String
    let backend: String
    let date: Date
    let seconds: Double
    let fps: Double
    let gpuMilliseconds: Double
    /// Zenless Zone Zero's DirectX 12 renderer on D3DMetal; absent in samples saved before it was recorded.
    var directX12: Bool? = nil
    /// The frame rate the session was held to (nil: the game's own limit); absent in older samples.
    var frameLimit: Int? = nil
    /// The game's own graphics level Gachapon set (`GameGraphicsLevel`), nil when the game kept its own.
    var graphicsLevel: String? = nil
    /// The percentage of the display's resolution Gachapon set, nil when the game kept its own.
    var resolutionScale: Int? = nil
    /// The frame rate nine of ten seconds reach, without loading stalls. Menus hide drops from the
    /// mean. Absent in older and very short samples.
    var low: Double? = nil
    /// The share of frames macOS showed straight from the game. Any window over the game, even an
    /// invisible one, makes macOS compose every frame instead, which costs GPU time and latency.
    var direct: Double? = nil
    /// The game's own graphics choices when the session started (`InGameGraphics.now`).
    var graphics: [String: Int]? = nil

    /// The frame rate that describes how the session felt.
    var pace: Double { min(fps, low ?? fps) }

    /// Whether the session ran at its limit, so the setup could have gone faster. Without a limit
    /// from Gachapon, a session near 60 most likely ran at the game's own.
    var capped: Bool {
        let limit = Double(frameLimit ?? 60)
        return pace >= 0.9 * limit && (frameLimit != nil || pace <= 1.05 * limit)
    }

    /// Whether ZZZ showed generated frames between the rendered ones.
    var generatesFrames: Bool { graphics?[ZenlessGraphics.frameGeneration] ?? 0 != 0 }

    /// Held at a limit under 60: it shows the limit, not whether the setup reaches 60.
    var heldLow: Bool { capped && (frameLimit ?? 60) < 60 }
}

/// Measures a finished session with `metalperftrace`, which reads frame timing the system already
/// records for every Metal layer: nothing is injected into the game and no overlay is shown.
enum GamePerformance {
    static let tool = URL(fileURLWithPath: "/usr/bin/metalperftrace")
    /// Long sessions measure their last stretch; the trace holds every process and grows about 3 MB a minute.
    static let window: TimeInterval = 15 * 60

    /// The time range worth measuring: past the loading screen, at most `window` long, at least a minute.
    static func range(start: Date, end: Date) -> (start: Date, end: Date)? {
        let from = max(start.addingTimeInterval(30), end.addingTimeInterval(-window))
        return end.timeIntervalSince(from) >= 60 ? (from, end) : nil
    }

    /// The game's busiest Metal layer in an `overview --json` report. Frames shown on glass and
    /// frames macOS skipped (a covered window) both count, so FPS is what the game rendered.
    static func sample(from json: Data, game: String, backend: String, directX12: Bool = false, frameLimit: Int? = nil,
        graphicsLevel: String? = nil, resolutionScale: Int? = nil, date: Date) -> PerformanceSample? {
        guard let processes = try? JSONSerialization.jsonObject(with: json) as? [[String: Any]] else { return nil }
        var best: (frames: Double, active: Double, gpu: Double, gpuCount: Double, timeline: [[String: Any]])?
        for process in processes {
            for layer in process["Layers"] as? [[String: Any]] ?? [] {
                guard let total = layer["Total Session Stats"] as? [String: Any], let active = total["Time Active (sec)"] as? Double else { continue }
                var frames = 0.0, gpu = 0.0, gpuCount = 0.0
                for key in ["Presented Frame Stats", "Skipped Frame Stats"] {
                    guard let stats = total[key] as? [String: Any] else { continue }
                    frames += stats["Frame Count"] as? Double ?? 0
                    let onGPU = stats["On-GPU Walltime Stats"] as? [String: Any]
                    gpu += onGPU?["Total (ms)"] as? Double ?? 0
                    gpuCount += onGPU?["Count"] as? Double ?? 0
                }
                if frames > (best?.frames ?? 0) { best = (frames, active, gpu, gpuCount, layer["Stats Timeline"] as? [[String: Any]] ?? []) }
            }
        }
        guard let best, best.active >= 30, best.gpuCount > 0 else { return nil }
        let detail = detail(best.timeline)
        return PerformanceSample(game: game, backend: backend, date: date, seconds: best.active,
            fps: best.frames / best.active, gpuMilliseconds: best.gpu / best.gpuCount, directX12: directX12, frameLimit: frameLimit,
            graphicsLevel: graphicsLevel, resolutionScale: resolutionScale, low: detail?.low, direct: detail?.direct)
    }

    /// Reads the per-second timeline. Seconds under 20 FPS are loading, not play; two minutes of
    /// play are needed before the slowest tenth means anything.
    static func detail(_ timeline: [[String: Any]]) -> (low: Double, direct: Double)? {
        var rates: [Double] = [], shown = 0.0, direct = 0.0
        for second in timeline {
            guard let active = second["Time Active (sec)"] as? Double, active >= 0.8 else { continue }
            let presented = second["Presented Frame Stats"] as? [String: Any], skipped = second["Skipped Frame Stats"] as? [String: Any]
            let onGlass = presented?["Frame Count"] as? Double ?? 0
            let rate = (onGlass + (skipped?["Frame Count"] as? Double ?? 0)) / active
            guard rate >= 20 else { continue }
            rates.append(rate); shown += onGlass
            direct += min(presented?["Detach Count"] as? Double ?? 0, onGlass)
        }
        guard rates.count >= 120 else { return nil }
        return (rates.sorted()[rates.count / 10], shown > 0 ? direct / shown : 0)
    }

    /// Collects the range into a private temporary folder, summarizes Wine's processes and removes the trace.
    /// One at a time: overlapping collections share temporary files, so one can fail or return the other's session.
    static func measure(start: Date, end: Date, runner: any ProcessRunner = SystemProcessRunner()) async -> Data? {
        await queue.run {
            if let data = await collect(start: start, end: end, runner: runner) { return data }
            // Another tool on the Mac can collide the same way.
            return await collect(start: start, end: end, runner: runner)
        }
    }

    private static let queue = Queue()
    private actor Queue {
        private var last: Task<Data?, Never>?
        func run(_ work: @escaping @Sendable () async -> Data?) async -> Data? {
            let previous = last
            let task = Task { _ = await previous?.value; return await work() }
            last = task
            return await task.value
        }
    }

    private static func collect(start: Date, end: Date, runner: any ProcessRunner) async -> Data? {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("gachapon-perf-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let from = "@\(Int(start.timeIntervalSince1970))", to = "@\(Int(end.timeIntervalSince1970))"
        guard let collect = try? await bounded({ try await runner.run(tool, arguments: ["collect", "--start", from, "--end", to, "--json", folder.path],
                environment: [:], currentDirectory: nil) }), collect.exitCode == 0,
            let trace = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first(where: { $0.pathExtension == "atrc" }),
            let overview = try? await bounded({ try await runner.run(tool, arguments: ["overview", "--json", "--json-include-timeline", "--predicate", "processName BEGINSWITH \"wine\"", trace.path],
                environment: [:], currentDirectory: nil) }), overview.exitCode == 0 else { return nil }
        return overview.stdout
    }

    private static func bounded(_ work: @escaping @Sendable () async throws -> ProcessResult) async throws -> ProcessResult {
        try await withThrowingTaskGroup(of: ProcessResult.self) { group in
            group.addTask(operation: work)
            group.addTask { try await Task.sleep(for: .seconds(120)); throw LauncherError.io("metalperftrace timed out") }
            defer { group.cancelAll() }
            return try await group.next()!
        }
    }
}
