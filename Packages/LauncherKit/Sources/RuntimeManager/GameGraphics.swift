// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import CoreFoundation

/// A quality level for a game's own graphics settings, from the game's own presets.
public enum GameGraphicsLevel: String, Codable, Sendable, CaseIterable, Comparable {
    case lowest, low, medium, high
    public static func < (a: Self, b: Self) -> Bool { allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)! }
    public var lower: Self? { self == .lowest ? nil : Self.allCases[Self.allCases.firstIndex(of: self)! - 1] }
    public var higher: Self? { self == .high ? nil : Self.allCases[Self.allCases.firstIndex(of: self)! + 1] }
}

public struct GameResolution: Equatable, Sendable {
    public let width: Int, height: Int
    public init(width: Int, height: Int) { self.width = width; self.height = height }
}

/// What launch preparation sets in the game's own settings (its registry key in the prefix).
/// A nil choice puts back the values saved before Gachapon first changed them.
public struct GameGraphicsRequest: Equatable, Sendable {
    public enum Settings: Sendable, Equatable {
        /// Genshin Impact's `GENERAL_DATA` graphics lists.
        case genshin
        /// Star Rail's `GraphicsSettings_Model` JSON.
        case starRail
        /// Zenless Zone Zero's settings file in its data folder (see `ZenlessGraphics`).
        case zenless
        /// Only Unity's screen values.
        case screenOnly
    }
    public let registryKey: String
    public let settings: Settings
    public let level: GameGraphicsLevel?
    public let fullscreen: Bool?
    public let resolution: GameResolution?
    /// The game's ID and data folder, for settings kept in a file.
    public let gameID: String?
    public let dataFolder: URL?
    /// Single choices over the level, by `InGameGraphics` entry ID.
    public let options: [String: Int]
    /// ZZZ: whether DLSS or FSR reaches MetalFX; nil leaves the game's kind.
    public let dlss: Bool?
    public init(registryKey: String, settings: Settings, level: GameGraphicsLevel?, fullscreen: Bool?, resolution: GameResolution? = nil,
        gameID: String? = nil, dataFolder: URL? = nil, options: [String: Int] = [:], dlss: Bool? = nil) {
        self.registryKey = registryKey; self.settings = settings; self.level = level; self.fullscreen = fullscreen
        self.resolution = resolution; self.gameID = gameID; self.dataFolder = dataFolder; self.options = options; self.dlss = dlss
    }
}

/// The game's own settings are values in its prefix registry key. Gachapon only rewrites values
/// that already exist (the game creates them), only the entries a level covers, and saves the
/// original entries once so choosing the game's own settings puts them back.
public enum GameGraphics {
    static let maximumPayloadBytes = 1 << 20
    static let genshinData = "GENERAL_DATA_h2389025596"
    static let starRailModelPrefix = "GraphicsSettings_Model_h"
    static let starRailQuality = "GraphicsSettings_GraphicsQuality_h523255858"
    /// Unity's newer fullscreen mode (1 fullscreen window, 3 windowed) and older on/off flag.
    static let fullscreenMode = "Screenmanager Fullscreen mode_h3630240806"
    static let fullscreenFlag = "Screenmanager Is Fullscreen mode_h3981298716"

    static let resolutionWidth = "Screenmanager Resolution Width_h182942802"
    static let resolutionHeight = "Screenmanager Resolution Height_h2627697771"
    /// 1 makes Unity ignore the two values above in fullscreen.
    static let resolutionNative = "Screenmanager Resolution Use Native_h1405027254"

    public enum Value: Equatable, Sendable {
        case binary(Data), dword(Int)
    }

    /// Values of one key from `reg query`. Names can contain spaces; fields are separated by four.
    public static func parseQuery(_ output: String) -> [String: Value] {
        var result: [String: Value] = [:]
        for line in output.split(whereSeparator: \.isNewline) {
            let fields = line.components(separatedBy: "    ").filter { !$0.isEmpty }
            guard fields.count >= 3 else { continue }
            let data = fields[2...].joined().trimmingCharacters(in: .whitespaces)
            switch fields[1] {
            case "REG_BINARY": if let bytes = decodeHex(data) { result[fields[0]] = .binary(bytes) }
            case "REG_DWORD": if let number = Int(data.hasPrefix("0x") ? String(data.dropFirst(2)) : data, radix: 16) { result[fields[0]] = .dword(number) }
            default: break
            }
        }
        return result
    }

    /// Star Rail's own preset values (VeryLow to High) for the entries a level changes.
    static func starRailFields(_ level: GameGraphicsLevel) -> [String: Any] {
        let quality: Int = switch level { case .lowest: 1; case .low: 2; case .medium: 3; case .high: 4 }
        var fields: [String: Any] = ["RenderScale": level == .lowest ? 0.8 : 1.0]
        for key in ["ResolutionQuality", "LightQuality", "EnvDetailQuality", "ReflectionQuality", "SFXQuality", "BloomQuality"] { fields[key] = quality }
        // Star Rail's lowest preset keeps shadows and characters at Low.
        for key in ["ShadowQuality", "CharacterQuality"] { fields[key] = max(quality, 2) }
        return fields
    }

    /// Genshin's preset item indexes per level (the in-game list order, starting at 0) by entry
    /// type: 2 render resolution, 3 shadows, 4 visual effects, 5 SFX, 6 environment, 8 anti-aliasing,
    /// 9 volumetric fog, 10 reflections, 11 motion blur, 13 crowd density, 15 subsurface scattering,
    /// 17 anisotropic filtering, 19 global illumination; 18 is the preset itself.
    static func genshinItems(_ level: GameGraphicsLevel) -> [Int: Int] {
        switch level {
        case .lowest: [2: 1, 3: 0, 4: 0, 5: 0, 6: 0, 8: 0, 9: 0, 10: 0, 11: 0, 13: 1, 15: 0, 17: 0, 18: 0, 19: 0]
        case .low: [2: 8, 3: 1, 4: 1, 5: 1, 6: 1, 8: 1, 9: 0, 10: 0, 11: 0, 13: 1, 15: 1, 17: 1, 18: 1, 19: 0]
        case .medium: [2: 8, 3: 2, 4: 2, 5: 2, 6: 2, 8: 1, 9: 0, 10: 0, 11: 2, 13: 1, 15: 1, 17: 2, 18: 2, 19: 1]
        case .high: [2: 2, 3: 3, 4: 3, 5: 3, 6: 3, 8: 1, 9: 1, 10: 1, 11: 3, 13: 1, 15: 2, 17: 3, 18: 3, 19: 2]
        }
    }

    /// The new `graphicsData` and `globalPerfData` strings: the game reads the second and keeps the
    /// first in step, so both change, and only entries they already hold.
    /// Single options make the preset Custom, and entries nobody set go back to the player's own.
    static func genshinFields(_ object: [String: Any], own: [String: Any]?, level: GameGraphicsLevel?, options: [String: Int]) -> [String: Any]? {
        guard let graphicsText = object["graphicsData"] as? String, let perfText = object["globalPerfData"] as? String,
              var graphics = jsonObject(Data(graphicsText.utf8)), var perf = jsonObject(Data(perfText.utf8)),
              let grades = graphics["customVolatileGrades"] as? [[String: Any]], let items = perf["saveItems"] as? [[String: Any]] else { return nil }
        var indexes = own.map { InGameGraphics.genshin($0) }.map { Dictionary(uniqueKeysWithValues: $0.compactMap { key, value in Int(key).map { ($0, value) } }) } ?? [:]
        indexes.merge(level.map(genshinItems) ?? [:]) { $1 }
        indexes.merge(options.compactMap { key, value in Int(key).map { ($0, value) } }) { $1 }
        graphics["customVolatileGrades"] = grades.map { grade -> [String: Any] in
            guard let key = grade["key"] as? Int, let index = indexes[key] else { return grade }
            var grade = grade; grade["value"] = index + 1; return grade
        }
        if graphics["currentVolatielGrade"] != nil, let preset = options.isEmpty ? indexes[18] : -2 { graphics["currentVolatielGrade"] = preset + 1 }
        perf["saveItems"] = items.map { item -> [String: Any] in
            guard let type = item["entryType"] as? Int, let index = indexes[type] else { return item }
            var item = item; item["index"] = index; return item
        }
        guard let newGraphics = string(graphics), let newPerf = string(perf) else { return nil }
        return ["graphicsData": newGraphics, "globalPerfData": newPerf]
    }

    /// Replaces existing top-level entries, keeping the rest and a trailing NUL.
    static func rewrite(_ payload: Data, fields: [String: Any]) -> Data? {
        guard var object = jsonObject(payload) else { return nil }
        for (key, value) in fields where object[key] != nil { object[key] = value }
        guard var result = try? JSONSerialization.data(withJSONObject: object, options: .sortedKeys) else { return nil }
        if payload.last == 0 { result.append(0) }
        return result
    }

    private static func differs(_ object: [String: Any], _ fields: [String: Any]) -> Bool {
        fields.contains { key, value in object[key].map { !(($0 as AnyObject).isEqual(value)) } ?? false }
    }

    static func jsonObject(_ payload: Data) -> [String: Any]? {
        guard payload.count <= maximumPayloadBytes else { return nil }
        return try? JSONSerialization.jsonObject(with: payload.last == 0 ? payload.dropLast() : payload) as? [String: Any]
    }

    private static func string(_ object: [String: Any]) -> String? {
        (try? JSONSerialization.data(withJSONObject: object, options: .sortedKeys)).map { String(decoding: $0, as: UTF8.self) }
    }

    /// Original entries per value name, saved before the first change. Binary values keep their
    /// changed JSON entries; dwords keep their number under "".
    public typealias Backup = [String: [String: Any]]

    /// One planned registry write.
    public struct Write: Equatable, Sendable {
        public let name: String
        public let value: Value
    }

    /// The writes for a request over the key's current values, and the backup afterwards: entries
    /// a choice changes are saved first, and entries whose choice is nil come back from the backup.
    public static func plan(_ request: GameGraphicsRequest, values: [String: Value], backup: Backup) -> (writes: [Write], backup: Backup) {
        var backup = backup, writes: [Write] = []
        func set(_ name: String, fields: [String: Any]) {
            guard case .binary(let payload)? = values[name], let object = jsonObject(payload) else { return }
            let existing = fields.filter { object[$0.key] != nil }
            guard !existing.isEmpty else { return }
            var saved = backup[name] ?? [:]
            for key in existing.keys where saved[key] == nil { saved[key] = object[key] }
            backup[name] = saved
            if differs(object, existing), let rewritten = rewrite(payload, fields: existing) { writes.append(Write(name: name, value: .binary(rewritten))) }
        }
        func setNumber(_ name: String, _ number: Int) {
            guard case .dword(let current)? = values[name] else { return }
            if backup[name] == nil { backup[name] = ["": current] }
            if current != number { writes.append(Write(name: name, value: .dword(number))) }
        }
        func restore(_ names: [String]) {
            for name in names {
                guard let saved = backup.removeValue(forKey: name) else { continue }
                switch values[name] {
                case .binary(let payload)?:
                    if let object = jsonObject(payload), differs(object, saved), let rewritten = rewrite(payload, fields: saved) {
                        writes.append(Write(name: name, value: .binary(rewritten)))
                    }
                case .dword(let current)?:
                    if let number = saved[""] as? Int, number != current { writes.append(Write(name: name, value: .dword(number))) }
                case nil: break
                }
            }
        }

        let qualityNames: [String] = switch request.settings {
        case .genshin: [genshinData]
        case .starRail: values.keys.filter { $0.hasPrefix(starRailModelPrefix) }.sorted() + [starRailQuality]
        case .screenOnly, .zenless: []
        }
        if request.level != nil || !request.options.isEmpty {
            switch request.settings {
            case .genshin:
                if case .binary(let payload)? = values[genshinData], let object = jsonObject(payload),
                   let fields = genshinFields(object, own: backup[genshinData], level: request.level, options: request.options) { set(genshinData, fields: fields) }
            case .starRail:
                for name in qualityNames where name.hasPrefix(starRailModelPrefix) {
                    let single = request.options.map { key, value in (key, key == "RenderScale" ? Double(value) / 100 : value as Any) }
                    set(name, fields: (backup[name] ?? [:]).merging(request.level.map(starRailFields) ?? [:]) { $1 }.merging(single) { $1 })
                }
                // 0 is Custom: the game uses the model's values instead of a preset.
                setNumber(starRailQuality, 0)
            case .screenOnly, .zenless: break
            }
        } else {
            restore(qualityNames)
        }
        if let fullscreen = request.fullscreen {
            setNumber(fullscreenMode, fullscreen ? 1 : 3)
            setNumber(fullscreenFlag, fullscreen ? 1 : 0)
        } else {
            restore([fullscreenMode, fullscreenFlag])
        }
        if let resolution = request.resolution {
            setNumber(resolutionWidth, resolution.width)
            setNumber(resolutionHeight, resolution.height)
            setNumber(resolutionNative, 0)
        } else {
            restore([resolutionWidth, resolutionHeight, resolutionNative])
        }
        return (writes, backup)
    }

    static func decodeHex(_ hex: String) -> Data? {
        let bytes = Array(hex.utf8)
        guard bytes.count <= maximumPayloadBytes * 2, bytes.count.isMultiple(of: 2) else { return nil }
        var result = Data(capacity: bytes.count / 2)
        for index in stride(from: 0, to: bytes.count, by: 2) {
            guard let byte = UInt8(String(decoding: bytes[index...index + 1], as: UTF8.self), radix: 16) else { return nil }
            result.append(byte)
        }
        return result
    }

    static func encodeHex(_ payload: Data) -> String { payload.map { String(format: "%02x", $0) }.joined() }
}
