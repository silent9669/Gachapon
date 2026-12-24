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
    func measurePerformance(_ id: String, end: Date) {
        let started = performanceStarts.removeValue(forKey: id), graphics = sessionGraphics.removeValue(forKey: id)
        guard let started, let range = GamePerformance.range(start: started.date, end: end) else { return }
        Task.detached(priority: .utility) { [weak self] in
            // Whatever happens, the summary stops waiting.
            var measured: PerformanceSample?
            defer { Task { @MainActor [weak self, measured] in self?.finishMeasuring(id, measured) } }
            guard let json = await GamePerformance.measure(start: range.start, end: range.end),
                var sample = GamePerformance.sample(from: json, game: id, backend: started.backend, directX12: started.directX12,
                    frameLimit: started.frameLimit, graphicsLevel: started.graphicsLevel, resolutionScale: started.resolutionScale, date: range.end) else { return }
            sample.graphics = graphics
            measured = sample
            await self?.record(sample)
        }
    }

    /// Keeps samples in session order: sessions measured later from their logs can be older.
    func record(_ sample: PerformanceSample) {
        // A second measurement of a session replaces the first.
        var sample = sample
        if sample.graphics == nil { sample.graphics = performanceSamples.last { $0.game == sample.game && abs($0.date.timeIntervalSince(sample.date)) <= 60 }?.graphics }
        let others = performanceSamples.filter { $0.game != sample.game || $0.low != nil || abs($0.date.timeIntervalSince(sample.date)) > 60 }
        performanceSamples = Array((others + [sample]).sorted { $0.date < $1.date }.suffix(Self.performanceLimit))
        if let data = try? JSONEncoder().encode(performanceSamples) { defaults?.set(data, forKey: Self.performanceKey) }
    }

    /// Sessions in the logs that no sample covers yet: Gachapon was closed when they ended, or
    /// they ended before measuring (or measuring the slow seconds) existed. macOS keeps its Metal record for a few days.
    func unmeasuredSessions(_ sessions: [PlayedSession]) -> [PlayedSession] {
        sessions.filter { session in
            guard let range = GamePerformance.range(start: session.start, end: session.end) else { return false }
            let short = range.end.timeIntervalSince(range.start) < 180
            return !performanceSamples.contains {
                $0.game == session.game && ($0.low != nil || short) && $0.date >= session.start && $0.date <= session.end.addingTimeInterval(300)
            }
        }
    }

    /// The last two days only: macOS may have dropped older sessions, and asking again at every start is wasted work.
    func measureMissedSessions(measure: @escaping @Sendable (Date, Date) async -> Data? = { await GamePerformance.measure(start: $0, end: $1) }) {
        missedSessionsTask = Task { [weak self] in
            await self?.measurePlayedSessions(since: .now.addingTimeInterval(-2 * 86_400), limit: 2, measure: measure)
        }
    }

    /// Measures the recent sessions in the logs that have no sample yet, newest first.
    /// Each session takes macOS several seconds to collect, so only the newest few are measured, and
    /// one macOS no longer has is not tried again while Gachapon runs.
    func measurePlayedSessions(of game: String? = nil, since: Date = .now.addingTimeInterval(-7 * 86_400), limit: Int = 6,
        progress: (_ done: Int, _ total: Int) -> Void = { _, _ in },
        measure: @escaping @Sendable (Date, Date) async -> Data? = { await GamePerformance.measure(start: $0, end: $1) }) async {
        let logs = paths.logs
        let sessions = await Task.detached(priority: .utility) { PlayedSessions.scan(logs: logs, since: since) }.value
        let pending = unmeasuredSessions(sessions).filter { (game == nil || $0.game == game) && !performanceAttempts.contains($0.end) }.prefix(limit)
        for (index, session) in pending.enumerated() {
            // Collecting takes processor time a running game needs.
            guard !Task.isCancelled, liveLaunchGames.isEmpty else { return }
            progress(index, pending.count)
            performanceAttempts.insert(session.end)
            guard let range = GamePerformance.range(start: session.start, end: session.end) else { return }
            let json = await Task.detached(priority: .utility) { await measure(range.start, range.end) }.value
            if let json, let sample = GamePerformance.sample(from: json, game: session.game, backend: session.backend,
                directX12: session.directX12, frameLimit: session.frameLimit, graphicsLevel: session.graphicsLevel,
                resolutionScale: session.resolutionScale, date: range.end) { record(sample) }
        }
    }

    /// Whether the game runs its DirectX 12 renderer: only ZZZ has one, and only D3DMetal runs it.
    func usesDirectX12(_ game: String) -> Bool {
        let settings = launchSettings(for: game)
        return settings.directX12 && settings.backend == .d3dmetal && Recipes.recipe(for: game)?.supportsDirectX12 == true
    }

    /// The mean pace of a game's last five sessions on one graphics layer (and renderer, for ZZZ).
    func performance(for game: String, backend: RuntimeBackend, directX12: Bool = false) -> (fps: Double, gpuMilliseconds: Double, sessions: Int)? {
        let recent = performanceSamples.filter { $0.game == game && $0.backend == backend.rawValue && ($0.directX12 ?? false) == directX12 }.suffix(5)
        guard !recent.isEmpty else { return nil }
        let count = Double(recent.count)
        return (recent.map(\.pace).reduce(0, +) / count, recent.map(\.gpuMilliseconds).reduce(0, +) / count, recent.count)
    }
}
