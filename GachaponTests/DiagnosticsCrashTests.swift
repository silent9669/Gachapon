// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Testing
@testable import Gachapon

@Suite @MainActor struct DiagnosticsCrashTests {
    @Test func newestCrashEventWins() throws {
        let lines = [
            #"{"category":"launch","level":"warning","message":"Game crashed","metadata":{"category":"graphics","game":"genshin","module":"d3d11"}}"#,
            #"{"category":"launch","level":"warning","message":"Game crashed","metadata":{"category":"audio","game":"zzz","module":"xaudio2_9"}}"#,
            #"{"category":"launch","level":"info","message":"Session ended","metadata":{"game":"zzz"}}"#]
        let crash = try #require(DiagnosticsView.latestCrash(in: lines))
        #expect(crash.game == "zzz" && crash.category == "audio" && crash.module == "xaudio2_9")
        #expect(DiagnosticsView.latestCrash(in: [lines[2]]) == nil)
    }

    @Test func repeatedEventsFoldIntoTheNewest() {
        let entries = ["response", "response", "sweep", "response"].enumerated().map {
            LogEntry(line: #"{"category":"art","level":"info","message":"\#($1)","metadata":{"n":"\#($0)"}}"#)
        }
        let rows = DiagnosticsView.folded(entries)
        #expect(rows.map(\.count) == [2, 1, 1])
        #expect(rows[0].entry.details == "n=1")
    }
}
