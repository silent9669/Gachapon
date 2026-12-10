// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Testing
@testable import Gachapon

struct LaunchIntroTests {
    @Test func frameStartsHiddenAndEndsOnTheIcon() {
        let first = IntroTimeline.frame(at: 0)
        #expect(first.split == 0)
        #expect(first.starScale == 0)
        #expect(first.wordOpacity == 0)
        #expect(first.ringOpacity == 0)
        let last = IntroTimeline.frame(at: IntroTimeline.duration)
        #expect(last.split == 0)
        #expect(last.starScale == 1)
        #expect(last.wordOpacity == 1)
    }

    @Test func frameClampsOutsideTheTimeline() {
        #expect(IntroTimeline.frame(at: -1) == IntroTimeline.frame(at: 0))
        #expect(IntroTimeline.frame(at: 99) == IntroTimeline.frame(at: IntroTimeline.duration))
    }

    @Test func halvesSeparateDuringThePullAndRejoin() {
        #expect(IntroTimeline.frame(at: 0.9).split > 0)
        #expect(IntroTimeline.frame(at: 1.15).split > 0)
        #expect(IntroTimeline.frame(at: IntroTimeline.duration).split == 0)
    }

    @Test func ringAndSparklesAreInvisibleAtBothEnds() {
        let first = IntroTimeline.frame(at: 0)
        let last = IntroTimeline.frame(at: IntroTimeline.duration)
        #expect(first.ringOpacity == 0)
        #expect(first.sparkles == 0)
        #expect(last.ringOpacity == 0)
        #expect(last.sparkles == 0)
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
