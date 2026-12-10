// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Testing
import RuntimeManager

@Test
func runtimeManagerModuleLoads() {
    #expect(RuntimeManagerModule.self == RuntimeManagerModule.self)
}
