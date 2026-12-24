// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Launch
import RuntimeManager

/// A finished play session, read back from its session log.
struct PlayedSession: Equatable, Sendable {
    let game: String
    let backend: String
    let directX12: Bool
    /// The frame rate the session was held to; nil when the game kept its own limit.
    let frameLimit: Int?
    /// The game's own graphics level Gachapon set, if any.
    var graphicsLevel: String? = nil
    var resolutionScale: Int? = nil
    let start: Date
    let end: Date
}

/// Reads the session logs Gachapon writes for every launch: the header names the game, its
/// graphics settings and start time, and the log's last write is the session's end.
enum PlayedSessions {
    /// The header of one log; nil unless the session ended.
    static func parse(_ text: String, end: Date) -> PlayedSession? {
        var fields: [Substring: Substring] = [:]
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[..<colon]
            if fields[key] == nil { fields[key] = line[line.index(after: colon)...].drop { $0 == " " } }
        }
        guard text.contains("session ended:"), let game = fields["recipe"].map(String.init), let backend = fields["backend"].map(String.init),
              let start = fields["dateTime"].flatMap({ try? Date(String($0), strategy: .iso8601) }), end > start else { return nil }
        let settings = fields["settings"].map(String.init) ?? ""
        let flag = { (name: String) in settings.contains("\(name): true") }
        let value = { (name: String) -> Int? in
            guard let range = settings.range(of: "\(name): ") else { return nil }
            let rest = settings[range.upperBound...]
            return rest.hasPrefix("nil") ? nil : Int(rest.drop { !$0.isNumber }.prefix { $0.isNumber })
        }
        let directX12 = (backend == "d3dmetal" || GameEngine.labeled(backend) != nil) && flag("directX12") && Recipes.recipe(for: game)?.supportsDirectX12 == true
        // "gameGraphics: Optional(RuntimeManager.GameGraphicsLevel.low)"
        let level = settings.range(of: #"gameGraphics: Optional\([A-Za-z.]*\.([a-z]+)\)"#, options: .regularExpression)
            .map { String(settings[$0].dropLast().split(separator: ".").last ?? "") }
        return PlayedSession(game: game, backend: backend, directX12: directX12,
            frameLimit: flag("unlockFPS") ? value("unlockTarget") : value("frameLimit"), graphicsLevel: settings.contains("inGameOptions: Optional(") ? "custom" : level,
            resolutionScale: value("resolutionScale"), start: start, end: end)
    }

    /// Finished sessions logged since `since`, newest first.
    static func scan(logs: URL, since: Date) -> [PlayedSession] {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: logs, includingPropertiesForKeys: Array(keys))) ?? []
        return files.compactMap { file -> PlayedSession? in
            guard file.pathExtension == "log", file.lastPathComponent != "macgacha.log",
                  let end = try? file.resourceValues(forKeys: keys).contentModificationDate, end >= since,
                  let handle = try? FileHandle(forReadingFrom: file) else { return nil }
            defer { try? handle.close() }
            // The header comes first and the end line last; game output in between can be long.
            let head = (try? handle.read(upToCount: 16_384)) ?? Data()
            let size = (try? handle.seekToEnd()) ?? 0
            try? handle.seek(toOffset: size > 16_384 ? size - 16_384 : 0)
            let tail = (try? handle.readToEnd()) ?? Data()
            return parse(String(decoding: head, as: UTF8.self) + "\n" + String(decoding: tail, as: UTF8.self), end: end)
        }
        .sorted { $0.end > $1.end }
    }
}
