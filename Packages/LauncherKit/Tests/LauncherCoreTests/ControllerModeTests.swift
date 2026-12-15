// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import LauncherCore
import Testing

@Suite(.timeLimit(.minutes(1))) struct ControllerModeTests {
    @Test func automaticUsesXInputOnlyWhereANativePadCantVibrate() {
        #expect(ControllerMode.allCases == [.automatic, .playStation, .xbox])
        for family in GameFamily.allCases {
            #expect(!ControllerMode.playStation.usesXInputCompatibility(for: family))
            #expect(ControllerMode.xbox.usesXInputCompatibility(for: family))
            #expect(ControllerMode.automatic.usesXInputCompatibility(for: family) == (family == .zzz))
        }
        #expect(!ControllerMode.automatic.usesXInputCompatibility(for: nil))
    }
}
