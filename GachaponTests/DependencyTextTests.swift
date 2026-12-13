// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Testing
@testable import Gachapon

@Test func dependencyNamesShowGachaponInsteadOfUpstreamBuildNames() {
    #expect(DependencyText.display("MacGacha Wine 11.22 · DXMT 0.80") == "Gachapon Wine 11.22 · DXMT 0.80")
    #expect(DependencyText.display("11.22-macgacha-1.2") == "11.22 Gachapon 1.2")
    #expect(DependencyText.display("wine-11.22-1") == "wine-11.22-1")
}
