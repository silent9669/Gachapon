// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore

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

    /// Whether the session ran at its limit, so the setup could have gone faster. Without a limit
    /// from Gachapon, a session near 60 most likely ran at the game's own.
    var capped: Bool {
        let limit = Double(frameLimit ?? 60)
        return fps >= 0.9 * limit && (frameLimit != nil || fps <= 1.05 * limit)
    }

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
        graphicsLevel: String? = nil, date: Date) -> PerformanceSample? {
        guard let processes = try? JSONSerialization.jsonObject(with: json) as? [[String: Any]] else { return nil }
        var best: (frames: Double, active: Double, gpu: Double, gpuCount: Double)?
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
                if frames > (best?.frames ?? 0) { best = (frames, active, gpu, gpuCount) }
            }
        }
        guard let best, best.active >= 30, best.gpuCount > 0 else { return nil }
        return PerformanceSample(game: game, backend: backend, date: date, seconds: best.active,
            fps: best.frames / best.active, gpuMilliseconds: best.gpu / best.gpuCount, directX12: directX12, frameLimit: frameLimit, graphicsLevel: graphicsLevel)
    }

    /// Collects the range into a private temporary folder, summarizes Wine's processes and removes the trace.
    static func measure(start: Date, end: Date, runner: any ProcessRunner = SystemProcessRunner()) async -> Data? {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("gachapon-perf-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let from = "@\(Int(start.timeIntervalSince1970))", to = "@\(Int(end.timeIntervalSince1970))"
        guard let collect = try? await bounded({ try await runner.run(tool, arguments: ["collect", "--start", from, "--end", to, "--json", folder.path],
                environment: [:], currentDirectory: nil) }), collect.exitCode == 0,
            let trace = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first(where: { $0.pathExtension == "atrc" }),
            let overview = try? await bounded({ try await runner.run(tool, arguments: ["overview", "--json", "--predicate", "processName BEGINSWITH \"wine\"", trace.path],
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
