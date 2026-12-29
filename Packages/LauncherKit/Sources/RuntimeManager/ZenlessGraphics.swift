// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore

/// Zenless Zone Zero keeps the choices of its settings menu in `GENERAL_DATA.bin`: masked JSON in a
/// .NET string record. The format and entry meanings follow Collapse Launcher. Only the numbers of
/// graphics entries the game already saved are ever changed; every other byte stays the same.
public enum ZenlessGraphics {
    public enum Entry: String, CaseIterable, Sendable {
        case preset = "3", renderResolution = "9", shadows = "10", volumetricFog = "13", reflections = "15"
        case effects = "16", globalIllumination = "12155", characterAnimation = "13162"
        case upscaler = "22004", upscalerQuality = "22005", frameGeneration = "22006"

        /// The options Gachapon offers for the entry. DLSS (upscaler 1) needs the NVIDIA GPU that only `CrossArch` shows the game, so a launch there writes it for FSR (`matching`).
        public var options: [Int] {
            switch self {
            case .preset, .volumetricFog, .reflections, .effects, .upscalerQuality: Array(0..<4)
            case .renderResolution, .shadows, .globalIllumination, .characterAnimation: Array(0..<3)
            case .upscaler, .frameGeneration: [0, 2]
            }
        }

        /// Not part of a graphics level: the upscaler works with every one of them.
        public var isUpscaler: Bool { self == .upscaler || self == .upscalerQuality }
        /// Set only when chosen itself, never by a level.
        public var isSeparate: Bool { isUpscaler || self == .frameGeneration }
    }

    /// What the upscaler and frame generation entries call each one.
    public static let dlss = 1, fsr = 2

    /// The choices with the kind that reaches MetalFX: DLSS on the engines that show an NVIDIA GPU, else FSR. Off stays off.
    public static func matching(_ values: [Entry: Int], dlss usesDLSS: Bool?) -> [Entry: Int] {
        guard let usesDLSS else { return values }
        var values = values
        for entry in [Entry.upscaler, .frameGeneration] where values[entry] == dlss || values[entry] == fsr { values[entry] = usesDLSS ? dlss : fsr }
        return values
    }

    /// The same by entry ID, as `InGameGraphics` keeps them.
    public static func matching(_ values: [String: Int], dlss: Bool?) -> [String: Int] {
        let known = Dictionary(uniqueKeysWithValues: values.compactMap { key, value in Entry(rawValue: key).map { ($0, value) } })
        return values.merging(matching(known, dlss: dlss).map { ($0.key.rawValue, $0.value) }) { $1 }
    }

    /// FSR drawing 59% of each side.
    public static let balancedUpscaler: [Entry: Int] = [.upscaler: 2, .upscalerQuality: 2]

    public static let path = "Persistent/LocalStorage/GENERAL_DATA.bin"
    static let maximumBytes = 1 << 20
    private static let header: [UInt8] = [0, 1, 0, 0, 0, 0xFF, 0xFF, 0xFF, 0xFF, 1, 0, 0, 0, 0, 0, 0, 0, 6, 1, 0, 0, 0]
    /// "UnityEngine.GameObject" with look-alike letters. A byte from 0xC0 up carries a flag for the next one.
    private static let mask = Array("Un\u{456}t\u{443}\u{395}ngin\u{435}.G\u{430}me\u{39F}bje\u{441}t".utf8)

    /// The menu's own presets: index per entry.
    static func values(_ level: GameGraphicsLevel) -> [Entry: Int] {
        let custom = 3
        return switch level {
        case .lowest: [.preset: custom, .renderResolution: 0, .shadows: 0, .volumetricFog: 0, .reflections: 0, .effects: 0, .globalIllumination: 0, .characterAnimation: 0]
        case .low: [.preset: custom, .renderResolution: 1, .shadows: 0, .volumetricFog: 1, .reflections: 1, .effects: 1, .globalIllumination: 0, .characterAnimation: 0]
        case .medium: [.preset: custom, .renderResolution: 1, .shadows: 1, .volumetricFog: 2, .reflections: 2, .effects: 2, .globalIllumination: 1, .characterAnimation: 0]
        case .high: [.preset: custom, .renderResolution: 1, .shadows: 2, .volumetricFog: 3, .reflections: 3, .effects: 3, .globalIllumination: 2, .characterAnimation: 1]
        }
    }

    /// What a level sets, for showing beside the game's current choices.
    public static func preview(_ level: GameGraphicsLevel) -> [Entry: Int] { values(level) }

    /// The player's own choices: the originals saved before Gachapon's first change, else what the game holds now.
    public static func own(dataFolder: URL, supportRoot: URL, gameID: String) -> [Entry: Int]? {
        guard let current = read(dataFolder: dataFolder) else { return nil }
        guard let fs = try? ContainedFileSystem(root: supportRoot), let path = try? backupPath(gameID),
              let data = try? fs.readFile(at: path, maxBytes: 4_096), let saved = try? JSONDecoder().decode([String: Int].self, from: data) else { return current }
        return current.merging(saved.compactMap { key, value in Entry(rawValue: key).map { ($0, value) } }) { $1 }
    }

    /// Frame generation: 0 off, 1 DLSS, 2 FSR.
    public static let frameGeneration = Entry.frameGeneration.rawValue

    static func backupPath(_ gameID: String) throws -> SafeRelativePath {
        try SafeRelativePath("Games/\(SafeIdentifier(gameID))/in-game-graphics.json")
    }

    /// The game's current choices, read without changing anything; nil when absent or unreadable.
    public static func read(dataFolder: URL) -> [Entry: Int]? {
        guard let fs = try? ContainedFileSystem(root: dataFolder), let path = try? SafeRelativePath(path),
              let data = try? fs.readFile(at: path, maxBytes: maximumBytes) else { return nil }
        return decode(data).flatMap(entries)
    }

    static func decode(_ data: Data) -> Data? {
        let bytes = [UInt8](data)
        guard bytes.starts(with: header) else { return nil }
        var index = header.count, length = 0, shift = 0
        while true {
            guard index < bytes.count, shift <= 21 else { return nil }
            let byte = bytes[index]; index += 1
            length |= Int(byte & 0x7F) << shift; shift += 7
            if byte < 0x80 { break }
        }
        guard index + length + 1 == bytes.count, bytes.last == 11 else { return nil }
        var text = Data(), raised = false
        for (position, byte) in bytes[index..<(index + length)].enumerated() {
            let key = mask[position % mask.count], value = byte ^ key
            if key >= 0xC0 { raised = value != 0 } else { text.append(raised ? value &+ 0x40 : value); raised = false }
        }
        return text
    }

    static func encode(_ text: Data) -> Data {
        var body = Data(), position = 0
        for character in text {
            var value = character, key = mask[position % mask.count]
            if key >= 0xC0 {
                let raised = value >= 0x40
                if raised { value -= 0x40 }
                body.append((raised ? 1 : 0) ^ key)
                position += 1; key = mask[position % mask.count]
            }
            body.append(value ^ key); position += 1
        }
        var result = Data(header), length = body.count
        while length >= 0x80 { result.append(UInt8(length & 0x7F) | 0x80); length >>= 7 }
        result.append(UInt8(length)); result.append(body); result.append(11)
        return result
    }

    static func entries(_ text: Data) -> [Entry: Int]? {
        guard let object = try? JSONSerialization.jsonObject(with: text) as? [String: Any],
              let map = object["SystemSettingDataMap"] as? [String: Any] else { return nil }
        return Dictionary(uniqueKeysWithValues: Entry.allCases.compactMap { entry in
            ((map[entry.rawValue] as? [String: Any])?["Data"] as? Int).map { (entry, $0) }
        })
    }

    /// Changes the numbers of entries the file already holds. Nil when the result wouldn't read back as asked.
    static func replacing(_ values: [Entry: Int], in text: Data) -> Data? {
        guard let current = entries(text), var result = String(data: text, encoding: .utf8) else { return nil }
        let wanted = values.filter { current[$0.key] != nil }
        for (entry, value) in wanted where current[entry] != value {
            guard let map = result.range(of: "\"SystemSettingDataMap\""),
                  let found = result.range(of: "\"\(entry.rawValue)\"\\s*:\\s*\\{[^{}]*?\"Data\"\\s*:\\s*-?[0-9]+", options: .regularExpression,
                      range: map.upperBound..<result.endIndex),
                  let number = result.range(of: "-?[0-9]+$", options: .regularExpression, range: found) else { return nil }
            result.replaceSubrange(number, with: String(value))
        }
        let data = Data(result.utf8)
        return entries(data) == current.merging(wanted) { $1 } ? data : nil
    }

    /// Sets a level and single choices over it, and puts the player's own choices back for everything
    /// else. An entry's original is saved outside the game's folder before its first change, and
    /// dropped once it's back, so entries Gachapon doesn't set stay the game's. Swapping DLSS and FSR for
    /// the engine isn't a choice of its own, so it keeps no original.
    static func apply(_ level: GameGraphicsLevel?, options: [Entry: Int] = [:], dlss: Bool? = nil, game: ContainedFileSystem, support: ContainedFileSystem, backup: SafeRelativePath) throws {
        let saved = try support.itemType(at: backup) == nil ? [:]
            : try JSONDecoder().decode([String: Int].self, from: support.readFile(at: backup, maxBytes: 4_096))
        let setsMenu = level != nil || options.keys.contains { !$0.isSeparate }
        let managed = Set(Entry.allCases.filter { $0.isSeparate ? options[$0] != nil : setsMenu })
        if managed.isEmpty && saved.isEmpty && dlss == nil { return }
        let file = try SafeRelativePath(path)
        guard try game.itemType(at: file) != nil, let text = decode(try game.readFile(at: file, maxBytes: maximumBytes)), let current = entries(text) else { return }
        let originals = saved.merging(current.filter { managed.contains($0.key) }.map { ($0.key.rawValue, $0.value) }) { old, _ in old }
        if originals != saved { try support.writeAtomically(try JSONEncoder().encode(originals), to: backup) }
        var target = Dictionary(uniqueKeysWithValues: originals.compactMap { key, value in Entry(rawValue: key).map { ($0, value) } })
        if let level { target.merge(values(level)) { $1 } }
        target.merge(options) { $1 }
        // Single choices only count while the game's preset is Custom.
        if setsMenu { target[.preset] = 3 }
        target = matching(current.merging(target) { $1 }, dlss: dlss)
        guard let changed = replacing(target, in: text) else { return }
        if changed != text { try game.writeAtomically(encode(changed), to: file) }
        let kept = originals.filter { key, _ in managed.contains { $0.rawValue == key } }
        if kept.isEmpty { if !saved.isEmpty { try support.removeItem(at: backup) } }
        else if kept != originals { try support.writeAtomically(try JSONEncoder().encode(kept), to: backup) }
    }
}
