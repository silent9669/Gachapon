// SPDX-License-Identifier: GPL-3.0-only
// MacGacha — https://github.com/deruta74/MacGacha — see LICENSE and NOTICE (additional term under GPL section 7(b)).
import Foundation
import Testing
import TestSupport
@testable import LauncherCore

@Suite struct UnityCrashReportTests {
    static let log = """
    WwiseUnity: Sound engine initialized successfully.
    Crash!!!
    StackWalker cannot find the latest dbghelp.dll
    C:\\windows\\system32\\XAudio2_9.dll:XAudio2_9.dll (00006FFFD4500000), size: 278528
      ERROR: SymGetSymFromAddr64, GetLastError: 'No more files.' (Address: 00006FFFD4510EAE)
    0x00006FFFD4510EAE (xaudio2_9) (function-name not available)
    0x00006FFFD61A9416 (aksoundengine) (function-name not available)
    0x00006FFFD616FB53 (aksoundengine) (function-name not available)
    0x00006FFFFFEE7B29 (kernel32) (function-name not available)
    ========== END OF STACKTRACE ===========
    0x0000000000000001 (ignored) after the end
    """

    @Test func parsesModulesInnermostFirstAndCategorizes() {
        let modules = UnityCrashReport.stackModules(playerLog: Self.log)
        #expect(modules == ["xaudio2_9", "aksoundengine", "kernel32"])
        #expect(UnityCrashReport.categorize(modules) == .audio)
        #expect(UnityCrashReport.categorize(["d3d11"]) == .graphics)
        #expect(UnityCrashReport.categorize(["mhypbase"]) == .antiCheat)
        #expect(UnityCrashReport.categorize([]) == .unknown)
        #expect(UnityCrashReport.stackModules(playerLog: "no crash here").isEmpty)
    }

    @Test func folderNamesSortChronologically() {
        let date = Date(timeIntervalSince1970: 1_796_787_441.5)
        #expect(UnityCrashReport.folderName(for: date) == "Crash_2026-12-09_033721500")
    }

    @Test func scanFindsOnlyCrashesSinceSessionStart() async throws {
        try await BlockingIO.run {
        let temp = try TempDir()
        let game = try #require(GameDefinition.find("zzz"))
        let crashes = temp.url.appendingPathComponent("drive_c/users/me/AppData/Local/Temp/miHoYo/ZenlessZoneZero/Crashes")
        for name in ["Crash_2026-12-08_113434091", "Crash_2026-12-09_032721060"] {
            let folder = crashes.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(Self.log.utf8).write(to: folder.appendingPathComponent("Player.log"))
        }
        let since = Date(timeIntervalSince1970: 1_796_700_000) // 2026-12-08T03:20Z
        let all = try UnityCrashReport.scan(prefix: temp.url, game: game, since: since)
        #expect(all.map(\.folder) == ["Crash_2026-12-09_032721060", "Crash_2026-12-08_113434091"])
        let recent = try UnityCrashReport.scan(prefix: temp.url, game: game, since: Date(timeIntervalSince1970: 1_796_780_000))
        #expect(recent.map(\.folder) == ["Crash_2026-12-09_032721060"])
        #expect(recent.first?.category == .audio)
        }
    }
}
