// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import RuntimeManager
import Testing
@testable import Gachapon

@Test func dependencyNamesShowGachaponInsteadOfUpstreamBuildNames() {
    #expect(DependencyText.display("MacGacha Wine 11.22 · DXMT 0.80") == "Gachapon Wine 11.22 · DXMT 0.80")
    #expect(DependencyText.display("11.22-macgacha-1.2") == "11.22 Gachapon 1.2")
    #expect(DependencyText.display("wine-11.22-1") == "wine-11.22-1")
}

@Test func graphicsVersionsAreReadFromTheirIDsAndSortNewestFirst() throws {
    let patched = try #require(RuntimeBuild(id: "d3dmetal-wine11.22mg1.4-gptk4.0b3-macgacha0.1.3"))
    #expect(patched.graphics == "4.0 beta 3" && patched.patch == "0.1.3" && patched.wineName == "Wine 11.22 (1.4)")
    #expect(RuntimeBuild(id: "dxmt-wine11.0cx-dxmt0.80")?.wineName == "CrossOver Wine 11.0")
    #expect(RuntimeBuild(id: "d3dmetal-wine11.20-gptk4.0b3")?.patch == nil)
    #expect(RuntimeBuild(id: "surround-audio-wine-11.22-2") == nil)
    let ids = ["dxmt-wine11.0-dxmt0.80", "dxmt-wine11.22mg1.4-dxmt0.80", "dxmt-wine11.22mg1.4-dxmt0.81", "dxmt-wine11.22mg1.10-dxmt0.80"]
    let sorted = ids.compactMap(RuntimeBuild.init(id:)).sorted(by: RuntimeBuild.isNewer)
    #expect(sorted.map { "\($0.graphics) \($0.wineName)" } == ["0.81 Wine 11.22 (1.4)", "0.80 Wine 11.22 (1.10)", "0.80 Wine 11.22 (1.4)", "0.80 Wine 11.0"])
}

/// Several catalog versions once read "Wine 11.22 · DXMT 0.80".
@MainActor @Test func everyBundledGraphicsVersionHasItsOwnName() throws {
    let url = try #require(Bundle.main.url(forResource: "runtime-manifest", withExtension: "json"))
    let builds = try RuntimeManifest.load(from: url).bundles.map { bundle in
        let build = try #require(RuntimeBuild(id: bundle.id.rawValue), "\(bundle.id.rawValue)")
        return [bundle.backend.rawValue, build.graphics, build.patch ?? "", build.wineName].joined(separator: " ")
    }
    #expect(!builds.isEmpty && Set(builds).count == builds.count)
}

/// DXMT 0.81 is offered but not recommended; it must not hide under Other Versions.
@Test @MainActor func theNewestVersionNeverFoldsAway() {
    func row(_ id: String) -> AppModel.RuntimeRow {
        AppModel.RuntimeRow(id: id, kindName: "DXMT", version: "", licenseName: "", state: .notInstalled,
            canImportGPTK: false, needsConsent: false, backend: .dxmt)
    }
    let old = row("dxmt-wine11.0-dxmt0.74"), recommended = row("dxmt-wine11.22mg1.4-dxmt0.80"), newest = row("dxmt-wine11.22mg1.4-dxmt0.81")
    let group = RuntimeVersionGroup(id: "bundle-dxmt", category: .runtimes, rows: [old, recommended, newest])
    #expect(group.newestFirst.map(\.id) == [newest.id, recommended.id, old.id])
    let folded = group.rows.filter { group.isFolded($0, active: nil, recommended: { $0 == recommended.id }) }
    #expect(folded.map(\.id) == [old.id])
}
