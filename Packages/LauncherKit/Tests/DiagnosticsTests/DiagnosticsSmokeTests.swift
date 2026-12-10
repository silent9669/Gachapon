// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Testing
import Diagnostics

@Test
func diagnosticsModuleLoads() {
    #expect(DiagnosticsModule.self == DiagnosticsModule.self)
}
