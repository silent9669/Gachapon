// SPDX-License-Identifier: GPL-3.0-only
// MacGacha — https://github.com/deruta74/MacGacha — see LICENSE and NOTICE (additional term under GPL section 7(b)).
import Foundation

/// A Unity crash folder written by the game inside its prefix (`Temp/<company>/<product>/Crashes/Crash_*`).
/// Only module names are kept: no paths, addresses or account data leave the parser.
public struct UnityCrashReport: Equatable, Sendable {
    public enum Category: String, Sendable { case audio, graphics, antiCheat, network, wine, game, unknown }
    public let folder: String
    /// Stack modules, innermost first, lowercased and deduplicated in order.
    public let modules: [String]
    public var category: Category { Self.categorize(modules) }

    public static func stackModules(playerLog: String) -> [String] {
        guard let start = playerLog.range(of: "Crash!!!", options: .backwards) else { return [] }
        var modules: [String] = []
        for line in playerLog[start.upperBound...].split(separator: "\n") {
            if line.contains("END OF STACKTRACE") { break }
            guard line.hasPrefix("0x"), let open = line.firstIndex(of: "("), let close = line[open...].firstIndex(of: ")") else { continue }
            let name = line[line.index(after: open)..<close].lowercased()
            if !name.isEmpty, modules.last != name { modules.append(name) }
        }
        return modules
    }

    public static func categorize(_ modules: [String]) -> Category {
        guard let top = modules.first else { return .unknown }
        let audio = ["xaudio", "aksoundengine", "mmdevapi", "dsound", "winecoreaudio", "fmod", "criware"]
        let graphics = ["d3d", "dxgi", "dxmt", "metal", "nvngx", "nvapi", "winemetal", "vulkan"]
        if audio.contains(where: top.hasPrefix) { return .audio }
        if graphics.contains(where: top.hasPrefix) { return .graphics }
        if top.hasPrefix("mhyp") || top.hasPrefix("hoyokprotect") { return .antiCheat }
        if ["ws2_32", "winhttp", "wininet", "schannel", "zfproxyweb"].contains(top) { return .network }
        if ["ntdll", "kernel32", "kernelbase", "win32u", "user32", "winemac"].contains(top) { return .wine }
        if top.hasPrefix("unityplayer") || top.hasPrefix("gameassembly") { return .game }
        return .unknown
    }

    /// Crash folders created at or after `since`, newest first. Blocking I/O; bounded reads.
    public static func scan(prefix: URL, game: GameDefinition, since: Date, limit: Int = 4) throws -> [UnityCrashReport] {
        let fs = try ContainedFileSystem(root: prefix)
        let users = try SafeRelativePath("drive_c/users")
        guard (try? fs.itemType(at: users)) == .directory else { return [] }
        let cutoff = folderName(for: since)
        var reports: [UnityCrashReport] = []
        for user in try fs.contentsOfDirectory(at: users).prefix(32) where try fs.itemType(at: user) == .directory {
            for company in ["miHoYo", "Cognosphere"] {
                let crashes = try SafeRelativePath("\(user)/AppData/Local/Temp/\(company)/\(game.unityLogProductName)/Crashes")
                guard (try? fs.itemType(at: crashes)) == .directory else { continue }
                for folder in try fs.contentsOfDirectory(at: crashes) {
                    let name = folder.components.last ?? ""
                    guard name.hasPrefix("Crash_"), name >= cutoff, try fs.itemType(at: folder) == .directory else { continue }
                    let log = try SafeRelativePath("\(folder)/Player.log")
                    guard let data = try? fs.readFile(at: log, maxBytes: 64 << 20) else { continue }
                    reports.append(UnityCrashReport(folder: name, modules: stackModules(playerLog: String(decoding: data, as: UTF8.self))))
                }
            }
        }
        return Array(reports.sorted { $0.folder > $1.folder }.prefix(limit))
    }

    /// Unity names folders `Crash_yyyy-MM-dd_HHmmssSSS` in UTC.
    public static func folderName(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "'Crash_'yyyy-MM-dd'_'HHmmssSSS"
        return formatter.string(from: date)
    }
}
