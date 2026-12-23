// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore

/// Gachapon's own library. The graphics layers and Metal keep each game's compiled shaders in macOS's
/// cache folder and read them page by page while the game draws, so after a restart every first use
/// waits for the disk. Reading the files once before Play puts them in memory (a 500 MB cache: 2 s of
/// scattered waits became 0.02 s on an M3 Pro). The files are only read, or deleted when the player asks.
struct ShaderCache: Sendable {
    static let preloadKey = "shaderPreload"
    let root: URL

    /// The user's cache folder, `/private/var/folders/…/C`.
    static let system: ShaderCache? = {
        var buffer = [UInt8](repeating: 0, count: Int(PATH_MAX))
        let count = buffer.withUnsafeMutableBytes { confstr(_CS_DARWIN_USER_CACHE_DIR, $0.baseAddress?.assumingMemoryBound(to: CChar.self), $0.count) }
        guard count > 1, count <= buffer.count, let real = realpath(String(decoding: buffer.prefix(count - 1), as: UTF8.self), nil) else { return nil }
        defer { free(real) }
        return ShaderCache(root: URL(fileURLWithPath: String(cString: real), isDirectory: true))
    }()

    /// The game's own folders, by the names D3DMetal, DXMT and Metal give them. Other apps' caches sit beside them.
    func folders(for game: GameDefinition) -> [SafeRelativePath] {
        ["d3dm/\(game.executableName)", "dxmt/\(game.executableName)", "com.silent9669.gachapon.game.\(game.id)/com.apple.metal"]
            .compactMap { try? SafeRelativePath($0) }
    }

    private func files(for game: GameDefinition) -> [(path: SafeRelativePath, size: Int64)] {
        guard let fs = try? ContainedFileSystem(root: root) else { return [] }
        var pending = folders(for: game), files: [(SafeRelativePath, Int64)] = []
        while let path = pending.popLast() {
            switch try? fs.itemType(at: path) {
            case .directory: pending += (try? fs.contentsOfDirectory(at: path)) ?? []
            case .regularFile: files.append((path, (try? fs.size(at: path)) ?? 0))
            default: break
            }
        }
        return files
    }

    func size(for game: GameDefinition) async -> Int64 {
        (try? await BlockingIO.run { files(for: game).reduce(0) { $0 + $1.size } }) ?? 0
    }

    /// Never call it while the game runs. The game compiles its shaders again.
    func clear(_ game: GameDefinition) async throws {
        try await BlockingIO.run {
            let fs = try ContainedFileSystem(root: root)
            for folder in folders(for: game) where try fs.itemType(at: folder) != nil { try fs.removeItem(at: folder) }
        }
    }

    /// Reads the files into memory, small ones first, up to `limit` bytes. Returns the bytes read.
    @discardableResult func preload(_ game: GameDefinition, limit: Int64 = Self.limit()) async -> Int64 {
        (try? await BlockingIO.run {
            let fs = try ContainedFileSystem(root: root)
            var total: Int64 = 0
            for file in files(for: game).sorted(by: { $0.size < $1.size }) {
                guard !Task.isCancelled, total + file.size <= limit else { break }
                if (try? fs.readFile(at: file.path, chunkSize: 1 << 20) { _ in }) != nil { total += file.size }
            }
            return total
        }) ?? 0
    }

    /// A sixteenth of the memory, at most 1 GB, so a small Mac keeps its memory for the game.
    static func limit(memory: UInt64 = ProcessInfo.processInfo.physicalMemory) -> Int64 { Int64(min(memory / 16, 1 << 30)) }
}
