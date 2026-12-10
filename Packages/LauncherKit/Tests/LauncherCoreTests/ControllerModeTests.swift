// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import LauncherCore
import Testing

@Suite(.timeLimit(.minutes(1))) struct ControllerModeTests {
    @Test func onlyXboxUsesTheXInputRoute() {
        #expect(ControllerMode.allCases == [.playStation, .xbox])
        #expect(!ControllerMode.playStation.usesXInputCompatibility)
        #expect(ControllerMode.xbox.usesXInputCompatibility)
    }
}
