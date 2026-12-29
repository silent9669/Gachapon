// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore

/// A game's own graphics choices by entry ID: ZZZ's setting numbers, Genshin's entry types or Star
/// Rail's model keys, with the option index (`RenderScale` in percent). Reading changes nothing.
public struct InGameGraphics: Equatable, Sendable {
    /// What the game's saved settings hold now.
    public let now: [String: Int]
    /// The player's own choices, from before Gachapon's first change.
    public let own: [String: Int]

    public init(now: [String: Int], own: [String: Int]) { self.now = now; self.own = own }

    static let maximumRegistryBytes = 64 << 20

    /// The entries `level` sets, in the game's own values.
    public static func level(_ level: GameGraphicsLevel, settings: GameGraphicsRequest.Settings) -> [String: Int] {
        switch settings {
        case .genshin: Dictionary(uniqueKeysWithValues: GameGraphics.genshinItems(level).map { (String($0.key), $0.value) })
        case .starRail: starRail(GameGraphics.starRailFields(level))
        case .zenless: Dictionary(uniqueKeysWithValues: ZenlessGraphics.preview(level).map { ($0.key.rawValue, $0.value) })
        case .screenOnly: [:]
        }
    }

    /// The options the game's own menu has for an entry, in its order; none for an entry that can't be set by itself.
    public static func options(_ id: String, settings: GameGraphicsRequest.Settings) -> [Int] {
        switch (settings, id) {
        case (.zenless, _): ZenlessGraphics.Entry(rawValue: id).map { $0 == .preset ? [] : $0.options } ?? []
        // 90% was added to the end of the game's list.
        case (.genshin, "2"): [0, 1, 8, 2, 3, 4, 5, 6, 7]
        case (.genshin, "3"), (.genshin, "4"), (.genshin, "5"), (.genshin, "11"): Array(0..<4)
        case (.genshin, "6"), (.genshin, "17"): Array(0..<5)
        case (.genshin, "8"), (.genshin, "15"), (.genshin, "19"): Array(0..<3)
        case (.genshin, "9"), (.genshin, "10"), (.genshin, "13"): [0, 1]
        case (.starRail, "RenderScale"): Array(stride(from: 60, through: 200, by: 20))
        case (.starRail, "ShadowQuality"): [0, 2, 3, 4]
        case (.starRail, "CharacterQuality"): [2, 3, 4]
        case (.starRail, "SFXQuality"): Array(1...4)
        case (.starRail, "LightQuality"), (.starRail, "EnvDetailQuality"), (.starRail, "ReflectionQuality"): Array(1...5)
        case (.starRail, "BloomQuality"): Array(0...5)
        default: []
        }
    }

    /// The choices the next launch leaves the game with. Entries the game doesn't have aren't created.
    public func next(level: GameGraphicsLevel?, options: [String: Int]?, settings: GameGraphicsRequest.Settings) -> [String: Int] {
        var result = own
        for source in [level.map { Self.level($0, settings: settings) } ?? [:], options ?? [:]] {
            for (key, value) in source where result[key] != nil { result[key] = value }
        }
        return result
    }

    /// Reads ZZZ's file in its data folder, or the other games' registry values in a prefix.
    public static func read(game: GameDefinition, settings: GameGraphicsRequest.Settings, installRoot: URL, prefix: URL?, supportRoot: URL) -> InGameGraphics? {
        switch settings {
        case .screenOnly: return nil
        case .zenless:
            let folder = installRoot.appendingPathComponent(game.dataDirectoryName)
            guard let now = ZenlessGraphics.read(dataFolder: folder),
                  let own = ZenlessGraphics.own(dataFolder: folder, supportRoot: supportRoot, gameID: game.id) else { return nil }
            let keyed = { (values: [ZenlessGraphics.Entry: Int]) in Dictionary(uniqueKeysWithValues: values.map { ($0.key.rawValue, $0.value) }) }
            return InGameGraphics(now: keyed(now), own: keyed(own))
        case .genshin, .starRail:
            guard let prefix, let fs = try? ContainedFileSystem(root: prefix), let path = try? SafeRelativePath("user.reg"),
                  let data = try? fs.readFile(at: path, maxBytes: maximumRegistryBytes) else { return nil }
            let backup = (try? SafeRelativePath(".macgacha-game-settings.json")).flatMap { try? fs.readFile(at: $0, maxBytes: GameGraphics.maximumPayloadBytes) }
                .flatMap { try? JSONSerialization.jsonObject(with: $0) as? GameGraphics.Backup } ?? [:]
            return read(values: registry(String(decoding: data, as: UTF8.self), key: game.registryKey), settings: settings, backup: backup)
        }
    }

    static func read(values: [String: GameGraphics.Value], settings: GameGraphicsRequest.Settings, backup: GameGraphics.Backup) -> InGameGraphics? {
        let name = settings == .genshin ? GameGraphics.genshinData : values.keys.filter { $0.hasPrefix(GameGraphics.starRailModelPrefix) }.sorted().first
        guard let name, case .binary(let payload)? = values[name], let object = GameGraphics.jsonObject(payload) else { return nil }
        let entries = settings == .genshin ? genshin : starRail
        let now = entries(object)
        guard !now.isEmpty else { return nil }
        return InGameGraphics(now: now, own: entries(object.merging(backup[name] ?? [:]) { $1 }))
    }

    static func genshin(_ object: [String: Any]) -> [String: Int] {
        guard let text = object["globalPerfData"] as? String, let perf = GameGraphics.jsonObject(Data(text.utf8)),
              let items = perf["saveItems"] as? [[String: Any]] else { return [:] }
        let known = GameGraphics.genshinItems(.low)
        return items.reduce(into: [:]) { result, item in
            if let type = item["entryType"] as? Int, let index = item["index"] as? Int, known[type] != nil { result[String(type)] = index }
        }
    }

    private static func starRail(_ object: [String: Any]) -> [String: Int] {
        GameGraphics.starRailFields(.low).keys.reduce(into: [:]) { result, key in
            guard let number = object[key] as? NSNumber else { return }
            result[key] = key == "RenderScale" ? Int((number.doubleValue * 100).rounded()) : number.intValue
        }
    }

    /// The binary and dword values of one `HKCU` key in Wine's `user.reg` text.
    static func registry(_ text: String, key: String) -> [String: GameGraphics.Value] {
        let wanted = key.replacingOccurrences(of: "HKCU\\", with: "").lowercased()
        var result: [String: GameGraphics.Value] = [:], inside = false, pending = ""
        text.enumerateLines { line, stop in
            if pending.isEmpty, line.hasPrefix("[") {
                if inside { stop = true; return }
                inside = line.lastIndex(of: "]").map { unescape(line[line.index(after: line.startIndex)..<$0]).lowercased() == wanted } ?? false
                return
            }
            guard inside else { return }
            pending += line.trimmingCharacters(in: .whitespaces)
            // Long binary values continue on the next line after a backslash.
            if pending.hasSuffix(",\\") { pending.removeLast(); return }
            defer { pending = "" }
            guard pending.hasPrefix("\""), let end = pending.range(of: "\"=") else { return }
            let name = unescape(pending[pending.index(after: pending.startIndex)..<end.lowerBound]), value = pending[end.upperBound...]
            if value.hasPrefix("dword:"), let number = Int(value.dropFirst(6), radix: 16) { result[name] = .dword(number) }
            else if value.hasPrefix("hex:"), let data = GameGraphics.decodeHex(value.dropFirst(4).replacingOccurrences(of: ",", with: "")) { result[name] = .binary(data) }
        }
        return result
    }

    /// Wine writes a backslash as two and other characters as `\x` with up to four hex digits.
    private static func unescape(_ text: Substring) -> String {
        var units: [UInt16] = [], rest = Array(text.utf16)[...]
        while let unit = rest.popFirst() {
            guard unit == 0x5C, let next = rest.popFirst() else { units.append(unit); continue }
            guard next == 0x78 else { units.append(next); continue }
            let digits = rest.prefix(4).prefix { Character(UnicodeScalar($0) ?? " ").isHexDigit }
            units.append(UInt16(String(decoding: digits, as: UTF16.self), radix: 16) ?? 0x3F)
            rest = rest.dropFirst(digits.count)
        }
        return String(decoding: units, as: UTF16.self)
    }
}
