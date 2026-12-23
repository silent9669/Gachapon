// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
@testable import Gachapon

/// The shape of `metalperftrace overview --json`, trimmed to the fields Gachapon reads.
private func overview(presented: Int, skipped: Int, active: Double, gpuTotal: Double) -> Data {
    let stats: (Int, Double) -> [String: Any] = { frames, gpu in
        ["Frame Count": frames, "On-GPU Walltime Stats": ["Total (ms)": gpu, "Count": frames]]
    }
    let game: [String: Any] = ["Total Session Stats": ["Time Active (sec)": active,
        "Presented Frame Stats": stats(presented, gpuTotal / 2), "Skipped Frame Stats": stats(skipped, gpuTotal / 2)]]
    let idle: [String: Any] = ["Total Session Stats": ["Time Active (sec)": 600.0,
        "Presented Frame Stats": stats(3, 3), "Skipped Frame Stats": stats(0, 0)]]
    return try! JSONSerialization.data(withJSONObject: [["Process": "wine", "PID": 42, "Layers": [idle, game]]])
}

@Test func performanceCountsOnGlassAndSkippedFramesOfTheBusiestLayer() throws {
    let date = Date(timeIntervalSince1970: 1)
    // A covered window: every frame was skipped, yet the game rendered at 59 FPS.
    let sample = try #require(GamePerformance.sample(from: overview(presented: 1000, skipped: 34400, active: 600, gpuTotal: 35400 * 15),
        game: "petitplanet", backend: "d3dmetal", date: date))
    #expect(sample.fps == 59)
    #expect(sample.gpuMilliseconds == 15)
    #expect(sample.seconds == 600 && sample.game == "petitplanet" && sample.backend == "d3dmetal" && sample.date == date && sample.directX12 == false)
    let zzz = GamePerformance.sample(from: overview(presented: 3000, skipped: 0, active: 100, gpuTotal: 3000), game: "zzz", backend: "d3dmetal", directX12: true, date: date)
    #expect(zzz?.directX12 == true && zzz?.fps == 30)
    // Samples saved before the renderer was recorded still decode, as DirectX 11.
    let old = try JSONDecoder().decode(PerformanceSample.self, from: Data(#"{"game":"zzz","backend":"d3dmetal","date":0,"seconds":60,"fps":40,"gpuMilliseconds":9}"#.utf8))
    #expect(old.directX12 == nil)
    #expect(GamePerformance.sample(from: overview(presented: 100, skipped: 0, active: 10, gpuTotal: 100), game: "genshin", backend: "dxmt", date: date) == nil)
    #expect(GamePerformance.sample(from: Data("not json".utf8), game: "genshin", backend: "dxmt", date: date) == nil)
}

@Test func performanceMeasuresTheLastStretchPastLoading() throws {
    let start = Date(timeIntervalSince1970: 0)
    let long = try #require(GamePerformance.range(start: start, end: start.addingTimeInterval(3600)))
    #expect(long.start == start.addingTimeInterval(3600 - GamePerformance.window) && long.end == start.addingTimeInterval(3600))
    let short = try #require(GamePerformance.range(start: start, end: start.addingTimeInterval(120)))
    #expect(short.start == start.addingTimeInterval(30))
    #expect(GamePerformance.range(start: start, end: start.addingTimeInterval(80)) == nil)
}

/// Menus at 120 FPS lift the mean over a session whose play drops to 36, and an app over the game shows as composed frames.
@Test func slowSecondsAndCoveredFramesComeFromTheTimeline() throws {
    func second(_ frames: Double, direct: Bool) -> [String: Any] {
        ["Time Active (sec)": 1.0, "Presented Frame Stats": ["Frame Count": frames, "Detach Count": direct ? frames : 0.0]]
    }
    let loading = Array(repeating: second(3, direct: false), count: 30)
    let menus = Array(repeating: second(120, direct: true), count: 90), play = Array(repeating: second(36, direct: false), count: 60)
    let detail = try #require(GamePerformance.detail(loading + menus + play))
    #expect(detail.low == 36)
    #expect(abs(detail.direct - 10_800 / 12_960) < 0.001)
    #expect(GamePerformance.detail(loading + menus) == nil)
    var sample = PerformanceSample(game: "zzz", backend: "d3dmetal", date: .now, seconds: 180, fps: 72, gpuMilliseconds: 9, frameLimit: 60)
    #expect(sample.capped && sample.pace == 72)
    sample.low = detail.low
    #expect(!sample.capped && sample.pace == 36)
}
