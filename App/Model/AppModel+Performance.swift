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
                let sample = GamePerformance.sample(from: json, game: id, backend: started.backend, directX12: started.directX12, date: range.end) else { return }
            await self?.record(sample)
        }
    }

    func record(_ sample: PerformanceSample) {
        performanceSamples = Array((performanceSamples + [sample]).suffix(Self.performanceLimit))
        if let data = try? JSONEncoder().encode(performanceSamples) { defaults?.set(data, forKey: Self.performanceKey) }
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
