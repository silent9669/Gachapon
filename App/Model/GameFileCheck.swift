// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation

/// Files from the game's own `pkg_version` list that aren't on disk. A missing file such as
/// `GameAssembly.dll` otherwise only shows up as a Windows "Failed to load il2cpp" dialog.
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
                  let name = object["remoteName"] as? String, !name.hasPrefix("/"), !name.contains(".."),
                  !exists(name) else { continue }
            count += 1
            bytes += (object["fileSize"] as? NSNumber)?.int64Value ?? 0
            if sample.isEmpty { sample = name }
        }
        return count == 0 ? nil : Missing(count: count, bytes: bytes, sample: sample)
    }
}
