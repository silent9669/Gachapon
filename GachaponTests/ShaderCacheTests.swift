// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore
import Testing
@testable import Gachapon

@Suite struct ShaderCacheTests {
    @Test func readsAndClearsOnlyTheGamesOwnFolders() async throws {
        let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent("shaders-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        func write(_ path: String, _ bytes: Int) throws {
            let url = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(count: bytes).write(to: url)
        }
        try write("d3dm/ZenlessZoneZero.exe/shaders.cache/GPU/stage_cache.bin", 3000)
        try write("d3dm/ZenlessZoneZero.exe/shaders.cache/GPU/version.bin", 100)
        try write("dxmt/ZenlessZoneZero.exe/shaders_320.db", 500)
        try write("com.silent9669.gachapon.game.zzz/com.apple.metal/1/functions.data", 40)
        try write("com.silent9669.gachapon.game.zzz/settings", 7)
        try write("d3dm/other.exe/shaders.cache/stage_cache.bin", 9)
        // A link out of the cache folder is neither followed nor counted.
        try write("outside", 5)
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("d3dm/ZenlessZoneZero.exe/link"), withDestinationURL: root.appendingPathComponent("outside"))
        let cache = ShaderCache(root: root), zzz = try #require(GameDefinition.find("zzz"))
        #expect(await cache.size(for: zzz) == 3640)
        #expect(await cache.preload(zzz, limit: 10_000) == 3640)
        // Small files first; the one that doesn't fit is left out.
        #expect(await cache.preload(zzz, limit: 1000) == 640)
        try await cache.clear(zzz)
        #expect(await cache.size(for: zzz) == 0)
        for kept in ["d3dm/other.exe/shaders.cache/stage_cache.bin", "com.silent9669.gachapon.game.zzz/settings", "outside"] {
            #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent(kept).path))
        }
        // Nothing to clear is fine.
        try await cache.clear(zzz)
    }

    @Test func smallMacsKeepTheirMemory() {
        #expect(ShaderCache.limit(memory: 8 << 30) == 512 << 20)
        #expect(ShaderCache.limit(memory: 64 << 30) == 1 << 30)
        #expect(ShaderCache.system != nil)
    }
}
