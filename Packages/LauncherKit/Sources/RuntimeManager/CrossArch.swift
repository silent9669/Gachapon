// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore
import Security

/// What translates a game's Intel code. The other two run on the player's own MetalSharp Wine.
public enum GameEngine: String, Codable, CaseIterable, Sendable {
    case rosetta, crossArch, fex

    /// What performance samples and logs call it; Rosetta sessions go by their graphics layer.
    public var label: String? { self == .rosetta ? nil : rawValue.lowercased() }
    public static func labeled(_ label: String) -> GameEngine? { allCases.first { $0.label == label } }
}

/// MetalSharp Wine: an ARM64 Wine that runs a Windows game through Apple's CrossArchitecture or FEX
/// instead of Rosetta. Apple allows that only in an app signed for it, so Gachapon uses the player's own copy
/// in Applications and never changes, copies or ships it.
public enum CrossArch {
    public static let name = "MetalSharp Wine"
    public static let appName = "MetalSharp-Wine.app"
    public static let downloadPage = URL(string: "https://github.com/metalsharp/MetalSharp-Wine/releases/latest")!
    private static let team = #"anchor apple generic and certificate leaf[subject.OU] = "TQK8H7V7RP""#

    static let idPrefix = "crossarch-"
    public static func runs(_ bundleID: String) -> Bool { bundleID.hasPrefix(idPrefix) }

    public static func offered(to game: String) -> Bool { GameDefinition.find(game)?.family == .zzz }

    public static var folders: [URL] {
        [URL(fileURLWithPath: "/Applications", isDirectory: true),
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)]
    }

    /// The app's folder when it and the server Gachapon also starts carry MetalSharp's signature. Resources aren't hashed: they are gigabytes,
    /// and macOS checks the code it runs.
    public static func app(in folders: [URL] = folders, isTrusted: (URL) -> Bool = isSigned) -> URL? {
        folders.map { $0.appendingPathComponent(appName, isDirectory: true) }.first {
            FileManager.default.isExecutableFile(atPath: $0.appendingPathComponent("Contents/MacOS/wine").path)
                && FileManager.default.isExecutableFile(atPath: $0.appendingPathComponent("Contents/MacOS/wineserver").path) && isTrusted($0)
        }
    }

    public static func isSigned(_ app: URL) -> Bool {
        isSigned(app, as: team + #" and identifier "com.metalsharp.wine""#) && isSigned(app.appendingPathComponent("Contents/MacOS/wineserver"), as: team)
    }

    private static func isSigned(_ file: URL, as requirement: String) -> Bool {
        var code: SecStaticCode?, rule: SecRequirement?
        guard SecStaticCodeCreateWithPath(file as CFURL, [], &code) == errSecSuccess, let code,
            SecRequirementCreateWithString(requirement as CFString, [], &rule) == errSecSuccess, let rule else { return false }
        return SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSDoNotValidateResources), rule) == errSecSuccess
    }

    /// The app as a runtime. Its ID names the version, so another version gets a Windows folder of its own.
    public static func bundle(in folders: [URL] = folders, isTrusted: (URL) -> Bool = isSigned) throws -> InstalledRuntimeBundle {
        guard let app = app(in: folders, isTrusted: isTrusted) else { throw LauncherError.io("MetalSharp Wine is not installed") }
        let contents = app.appendingPathComponent("Contents", isDirectory: true), wine = contents.appendingPathComponent("MacOS/wine")
        let info = try PropertyListSerialization.propertyList(from: Data(contentsOf: contents.appendingPathComponent("Info.plist")), format: nil) as? [String: Any]
        guard let version = info?["CFBundleShortVersionString"] as? String else { throw LauncherError.io("MetalSharp Wine has no version") }
        let fs = try ContainedFileSystem(root: contents)
        var hasher = StreamingHasher(.sha256)
        try fs.readFile(at: SafeRelativePath("MacOS/wine")) { hasher.update($0) }
        return try InstalledRuntimeBundle(id: SafeIdentifier("\(idPrefix)metalsharp\(version)"), root: contents, wineBinary: wine,
            digest: hasher.finalize(), source: .download)
    }

    /// MetalSharp Wine adds drawing options to every program that has this file beside it. ZZZ's login browser
    /// takes no options but its own, so it quits and the game waits for it forever. The file therefore moves to
    /// Windows' system folder, where the browser still finds it and no program lives.
    public static func browserMarker(_ game: GameDefinition) -> SafeRelativePath? {
        try? SafeRelativePath("\(game.dataDirectoryName)/Plugins/x86_64/chrome_elf.dll")
    }

    static let browserMarkerCopy = "drive_c/windows/system/chrome_elf.dll"
    /// Gachapon 1.8.0 and 1.8.1 put the copy here, beside reg.exe, which then refused every command.
    static let misplacedBrowserMarker = "drive_c/windows/system32/chrome_elf.dll"

    /// Runs DirectX on the app's own Mullion (`dxmt` is its name there). On D3DMetal ZZZ only gets AMD's own FSR; Mullion
    /// shows it an NVIDIA GPU, and its DLSS and DLSS frame generation run on MetalFX.
    public static func environment(_ engine: GameEngine, frameLimit: Int? = nil) -> [String: String] {
        var environment = ["METALSHARP_CROSSARCHITECTURE": engine == .crossArch ? "1" : "0", "GRAPHICS_BACKEND": "dxmt",
            "MULLION_ENABLE_NVEXT": "1", "WINEMSYNC": "1"]
        if let frameLimit { environment["MULLION_CONFIG"] = "d3d11.preferredMaxFrameRate=\(frameLimit);d3d12.preferredMaxFrameRate=\(frameLimit)" }
        return environment
    }
}
