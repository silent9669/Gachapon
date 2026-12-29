// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation

/// Core runtime files from the game's own `pkg_version` list that aren't on disk. A missing file
/// such as `GameAssembly.dll` otherwise only shows up as a Windows "Failed to load il2cpp" dialog.
///
/// Entries under `StreamingAssets` or `Persistent` are skipped: games such as Zenless Zone Zero
/// and Honkai: Star Rail let players delete past story, video and audio resources from in-game
/// settings without updating `pkg_version`.
enum GameFileCheck {
    struct Missing: Equatable, Sendable { let count: Int; let bytes: Int64; let sample: String }

    static func missing(in folder: URL, fileManager: FileManager = .default) -> Missing? {
        guard let text = try? String(contentsOf: folder.appendingPathComponent("pkg_version"), encoding: .utf8) else { return nil }
        return missing(pkgVersion: text) { fileManager.fileExists(atPath: folder.appendingPathComponent($0).path) }
    }

    static func missing(pkgVersion: String, exists: (String) -> Bool) -> Missing? {
        var count = 0, bytes: Int64 = 0, sample = ""
        for line in pkgVersion.split(whereSeparator: \.isNewline) {
            guard let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let rawName = object["remoteName"] as? String else { continue }
            let name = rawName.replacingOccurrences(of: "\\", with: "/")
            guard !name.isEmpty, !name.hasPrefix("/"), !name.hasSuffix("/"), !name.contains(".."),
                  !isGameManagedResource(name), !exists(name) else { continue }
            count += 1
            bytes += (object["fileSize"] as? NSNumber)?.int64Value ?? 0
            if sample.isEmpty { sample = name }
        }
        return count == 0 ? nil : Missing(count: count, bytes: bytes, sample: sample)
    }

    private static func isGameManagedResource(_ path: String) -> Bool {
        path.split(separator: "/").dropLast().contains { component in
            let lower = component.lowercased()
            return lower == "streamingassets" || lower == "persistent"
        }
    }
}
