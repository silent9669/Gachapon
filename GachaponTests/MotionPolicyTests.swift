// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Testing
@testable import Gachapon

struct MotionPolicyTests {
    @Test func reducedWhenAnyInputAsksForIt() {
        #expect(MotionPolicy.reduced(user: false, system: false, gameRunning: false) == false)
        #expect(MotionPolicy.reduced(user: true, system: false, gameRunning: false) == true)
        #expect(MotionPolicy.reduced(user: false, system: true, gameRunning: false) == true)
        #expect(MotionPolicy.reduced(user: false, system: false, gameRunning: true) == true)
        #expect(MotionPolicy.reduced(user: true, system: true, gameRunning: true) == true)
    }
}
