// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Testing
import DownloadEngine

@Test
func downloadEngineModuleLoads() {
    #expect(DownloadEngineModule.self == DownloadEngineModule.self)
}
