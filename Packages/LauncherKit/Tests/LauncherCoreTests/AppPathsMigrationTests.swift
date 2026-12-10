// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
import TestSupport
@testable import LauncherCore

@Suite struct AppPathsMigrationTests {
    @Test func legacyFolderMovesOnceAndPrefixMarkersFollow() async throws {
        try await BlockingIO.run {
            let temp = try TempDir(), fm = FileManager.default
            let legacy = temp.url.appendingPathComponent("MacGacha")
            let prefix = legacy.appendingPathComponent("Prefixes/zzz-a")
            try fm.createDirectory(at: prefix, withIntermediateDirectories: true)
            let marker = #"{"game":"zzz","wineBinaryPath":"\#(legacy.path)/Runtimes/a/bin/wine"}"#
            try Data(marker.utf8).write(to: prefix.appendingPathComponent(".macgacha-prefix.json"))
            let paths = AppPaths.resolving(support: temp.url)
            #expect(paths.root.lastPathComponent == "Gachapon")
            #expect(!fm.fileExists(atPath: legacy.path))
            let moved = try Data(contentsOf: paths.prefixes.appendingPathComponent("zzz-a/.macgacha-prefix.json"))
            let object = try #require(try JSONSerialization.jsonObject(with: moved) as? [String: Any])
            #expect(object["wineBinaryPath"] as? String == paths.root.path + "/Runtimes/a/bin/wine")
            #expect(object["game"] as? String == "zzz")
            #expect(AppPaths.resolving(support: temp.url).root == paths.root)
        }
    }

    @Test func activeLaunchKeepsLegacyFolder() async throws {
        try await BlockingIO.run {
            let temp = try TempDir(), fm = FileManager.default
            let game = temp.url.appendingPathComponent("MacGacha/Games/zzz")
            try fm.createDirectory(at: game, withIntermediateDirectories: true)
            try Data("{}".utf8).write(to: game.appendingPathComponent("launch-session.json"))
            #expect(AppPaths.resolving(support: temp.url).root.lastPathComponent == "MacGacha")
            #expect(!fm.fileExists(atPath: temp.url.appendingPathComponent("Gachapon").path))
        }
    }

    @Test func freshInstallUsesNewFolder() {
        let support = URL(fileURLWithPath: "/nonexistent-\(UUID().uuidString)")
        #expect(AppPaths.resolving(support: support).root == support.appendingPathComponent("Gachapon", isDirectory: true))
    }
}
