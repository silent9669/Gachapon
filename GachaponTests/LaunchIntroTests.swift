// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Testing
@testable import Gachapon

struct LaunchIntroTests {
    @Test func startsOffScreenAndEndsOnTheIcon() {
        let first = IntroTimeline.frame(at: 0)
        #expect(first.height == 1 && first.split == 0 && first.starScale == 0 && first.word == 0 && first.glow == 0 && first.burst == 0)
        let last = IntroTimeline.frame(at: IntroTimeline.duration)
        #expect(last.height == 0 && last.stretch == 1 && last.rotation == 0 && last.split == 0)
        #expect(last.starScale == 1 && last.starLift == 0 && last.starSpin == 360)
        #expect(last.word == 1 && last.glow == 0 && last.burst == 0)
        #expect((0 ..< 8).allSatisfy { IntroTimeline.letter($0, of: 8, word: last.word) == 1 })
    }

    @Test func frameClampsOutsideTheTimeline() {
        #expect(IntroTimeline.frame(at: -1) == IntroTimeline.frame(at: 0))
        #expect(IntroTimeline.frame(at: 99) == IntroTimeline.frame(at: IntroTimeline.duration))
    }

    @Test func theCapsuleOpensOnlyAfterLandingAndTheStarReturnsBeforeTheEnd() {
        #expect(IntroTimeline.frame(at: 1.2).split == 0 && IntroTimeline.frame(at: 1.2).height == 0)
        #expect(IntroTimeline.frame(at: 1.7).split > 0.9 && IntroTimeline.frame(at: 1.7).starLift > 0.5)
        #expect(IntroTimeline.frame(at: 2.25).split == 0 && IntroTimeline.frame(at: 2.25).starLift == 0)
    }

    /// Nothing jumps: no value moves more than a fast frame's worth between 120 Hz frames.
    @Test func motionIsContinuous() {
        var previous = IntroTimeline.frame(at: 0)
        for step in 1 ... Int(IntroTimeline.duration * 120) {
            let next = IntroTimeline.frame(at: Double(step) / 120)
            #expect(abs(next.height - previous.height) < 0.06 && abs(next.stretch - previous.stretch) < 0.06)
            #expect(abs(next.split - previous.split) < 0.15 && abs(next.starLift - previous.starLift) < 0.15)
            #expect(next.height >= 0)
            previous = next
        }
    }

    @Test func shouldPlayOnlyWithMotionAllowedAndNoOtherDebugArguments() {
        #expect(LaunchIntro.shouldPlay(arguments: ["Gachapon"], userReduceMotion: false, systemReduceMotion: false) == true)
        #expect(LaunchIntro.shouldPlay(arguments: ["Gachapon"], userReduceMotion: true, systemReduceMotion: false) == false)
        #expect(LaunchIntro.shouldPlay(arguments: ["Gachapon"], userReduceMotion: false, systemReduceMotion: true) == false)
        #expect(LaunchIntro.shouldPlay(arguments: ["Gachapon", "-GachaponDebugGame", "genshin"],
            userReduceMotion: false, systemReduceMotion: false) == false)
        #expect(LaunchIntro.shouldPlay(arguments: ["Gachapon", "-GachaponDebugIntro"],
            userReduceMotion: false, systemReduceMotion: false) == true)
    }
}
