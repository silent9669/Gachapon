// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Launch
import RuntimeManager

@MainActor extension AppModel {
    private static let performanceKey = "performanceSamples"
    private static let performanceLimit = 100

    static func loadPerformanceSamples(_ defaults: UserDefaults?) -> [PerformanceSample] {
        guard let data = defaults?.data(forKey: performanceKey) else { return [] }
        return (try? JSONDecoder().decode([PerformanceSample].self, from: data)) ?? []
    }

    /// Measures the session that just ended, off the main actor and after the game is gone.
    func measurePerformance(_ id: String) {
        guard let started = performanceStarts.removeValue(forKey: id),
            let range = GamePerformance.range(start: started.date, end: .now) else { return }
        Task.detached(priority: .utility) { [weak self] in
            guard let json = await GamePerformance.measure(start: range.start, end: range.end),
                let sample = GamePerformance.sample(from: json, game: id, backend: started.backend, directX12: started.directX12,
                    frameLimit: started.frameLimit, graphicsLevel: started.graphicsLevel, date: range.end) else { return }
            await self?.record(sample)
        }
    }

    /// Keeps samples in session order: sessions measured later from their logs can be older.
    func record(_ sample: PerformanceSample) {
        performanceSamples = Array((performanceSamples + [sample]).sorted { $0.date < $1.date }.suffix(Self.performanceLimit))
        if let data = try? JSONEncoder().encode(performanceSamples) { defaults?.set(data, forKey: Self.performanceKey) }
    }

    /// Sessions in the logs that no sample covers yet: Gachapon was closed when they ended, or
    /// they ended before measuring existed. macOS keeps its Metal record for a few days.
    func unmeasuredSessions(_ sessions: [PlayedSession]) -> [PlayedSession] {
        sessions.filter { session in
            GamePerformance.range(start: session.start, end: session.end) != nil && !performanceSamples.contains {
                $0.game == session.game && $0.date >= session.start && $0.date <= session.end.addingTimeInterval(300)
            }
        }
    }

    /// Measures the recent sessions in the logs that have no sample yet, newest first.
    /// Each session takes macOS several seconds to collect, so only the newest few are measured, and
    /// one macOS no longer has is not tried again while Gachapon runs.
    func measurePlayedSessions(since: Date = .now.addingTimeInterval(-7 * 86_400), limit: Int = 6,
        progress: (_ done: Int, _ total: Int) -> Void = { _, _ in },
        measure: @escaping @Sendable (Date, Date) async -> Data? = { await GamePerformance.measure(start: $0, end: $1) }) async {
        let logs = paths.logs
        let sessions = await Task.detached(priority: .utility) { PlayedSessions.scan(logs: logs, since: since) }.value
        let pending = unmeasuredSessions(sessions).filter { !liveLaunchGames.contains($0.game) && !performanceAttempts.contains($0.end) }.prefix(limit)
        for (index, session) in pending.enumerated() {
            progress(index, pending.count)
            performanceAttempts.insert(session.end)
            guard !Task.isCancelled, let range = GamePerformance.range(start: session.start, end: session.end) else { return }
            let json = await Task.detached(priority: .utility) { await measure(range.start, range.end) }.value
            if let json, let sample = GamePerformance.sample(from: json, game: session.game, backend: session.backend,
                directX12: session.directX12, frameLimit: session.frameLimit, graphicsLevel: session.graphicsLevel, date: range.end) { record(sample) }
        }
    }

    /// Whether the game runs its DirectX 12 renderer: only ZZZ has one, and only D3DMetal runs it.
    func usesDirectX12(_ game: String) -> Bool {
        let settings = launchSettings(for: game)
        return settings.directX12 && settings.backend == .d3dmetal && Recipes.recipe(for: game)?.supportsDirectX12 == true
    }

    /// The mean of a game's last five sessions on one graphics layer (and renderer, for ZZZ).
    func performance(for game: String, backend: RuntimeBackend, directX12: Bool = false) -> (fps: Double, gpuMilliseconds: Double, sessions: Int)? {
        let recent = performanceSamples.filter { $0.game == game && $0.backend == backend.rawValue && ($0.directX12 ?? false) == directX12 }.suffix(5)
        guard !recent.isEmpty else { return nil }
        let count = Double(recent.count)
        return (recent.map(\.fps).reduce(0, +) / count, recent.map(\.gpuMilliseconds).reduce(0, +) / count, recent.count)
    }
}
