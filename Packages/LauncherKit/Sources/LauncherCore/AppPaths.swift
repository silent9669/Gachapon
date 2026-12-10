// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation

public struct AppPaths: Sendable {
    public let root: URL
    public let stagingName = ".macgacha-staging"

    public init(root: URL) {
        self.root = root
    }

    public static func standard() -> AppPaths {
        resolving(support: FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true))
    }

    /// Moves the pre-rename data folder once. A live or unrecovered launch keeps the old
    /// folder in use until it is resolved, so recovery never loses track of hidden files.
    public static func resolving(support: URL) -> AppPaths {
        let current = support.appendingPathComponent("Gachapon", isDirectory: true)
        let legacy = support.appendingPathComponent(legacyFolderName, isDirectory: true)
        let fm = FileManager.default
        var isDirectory: ObjCBool = false
        guard !fm.fileExists(atPath: current.path), fm.fileExists(atPath: legacy.path, isDirectory: &isDirectory),
              isDirectory.boolValue else { return AppPaths(root: current) }
        let games = (try? fm.contentsOfDirectory(atPath: legacy.appendingPathComponent("Games").path)) ?? []
        guard !games.contains(where: { fm.fileExists(atPath: legacy.appendingPathComponent("Games/\($0)/launch-session.json").path) }),
              rename(legacy.path, current.path) == 0 else { return AppPaths(root: legacy) }
        rewritePrefixMarkers(in: current, from: legacy.path, to: current.path)
        return AppPaths(root: current)
    }

    public static let legacyFolderName = "MacGacha"

    /// Prefix markers record the Wine path; keep them matching so the move needs no prefix upgrade.
    private static func rewritePrefixMarkers(in root: URL, from old: String, to new: String) {
        let prefixes = root.appendingPathComponent("Prefixes")
        for name in (try? FileManager.default.contentsOfDirectory(atPath: prefixes.path)) ?? [] {
            let marker = prefixes.appendingPathComponent(name).appendingPathComponent(".macgacha-prefix.json")
            guard let data = try? Data(contentsOf: marker),
                  var object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let path = object["wineBinaryPath"] as? String, path.hasPrefix(old + "/") else { continue }
            object["wineBinaryPath"] = new + path.dropFirst(old.count)
            guard let updated = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes]) else { continue }
            try? updated.write(to: marker, options: .atomic)
        }
    }

    public var games: URL { root.appendingPathComponent("Games", isDirectory: true) }

    public var runtimes: URL { root.appendingPathComponent("Runtimes", isDirectory: true) }
    public var prefixes: URL { root.appendingPathComponent("Prefixes", isDirectory: true) }
    public var logs: URL { root.appendingPathComponent("Logs", isDirectory: true) }
    public var consent: URL { root.appendingPathComponent("consent.json") }

    public func ensureExists(_ url: URL) throws {
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        } catch {
            throw LauncherError.io(error.localizedDescription)
        }
    }
}
