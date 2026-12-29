// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
import LauncherCore
import RuntimeManager
import Launch

@Suite struct CrossArchTests {
    private func environment(_ game: String, _ change: (inout LaunchSettings) -> Void) throws -> [String: String] {
        var settings = LaunchSettings.defaults(for: game); change(&settings)
        return try LaunchResolver.resolve(recipe: #require(Recipes.recipe(for: game)), settings: settings,
            installRoot: URL(fileURLWithPath: "/Games/x"), prefix: URL(fileURLWithPath: "/Prefixes/x"), wineBinary: URL(fileURLWithPath: "/Applications/MetalSharp-Wine.app/Contents/MacOS/wine"),
            proxyPort: 1, componentRoots: [.steamShim: URL(fileURLWithPath: "/shim"), .jadeite: URL(fileURLWithPath: "/jadeite")], baseEnvironment: [:]).environment
    }

    @Test func onlyZenlessOnD3DMetalUsesItAndOnlyWhenAsked() throws {
        let off = try environment("zzz") { _ in }
        #expect(off["METALSHARP_CROSSARCHITECTURE"] == nil && off["WINEESYNC"] == "1")
        let on = try environment("zzz") { $0.engine = .crossArch }
        #expect(on["METALSHARP_CROSSARCHITECTURE"] == "1" && on["GRAPHICS_BACKEND"] == "dxmt" && on["MULLION_ENABLE_NVEXT"] == "1" && on["WINEMSYNC"] == "1" && on["WINEESYNC"] == nil)
        let fex = try environment("zzz") { $0.engine = .fex }
        #expect(fex["METALSHARP_CROSSARCHITECTURE"] == "0" && fex["GRAPHICS_BACKEND"] == "dxmt")
        let limited = try environment("zzz") { $0.engine = .crossArch; $0.frameLimit = 120 }
        #expect(limited["MULLION_CONFIG"] == "d3d11.preferredMaxFrameRate=120;d3d12.preferredMaxFrameRate=120" && limited["D3DM_MAX_FPS"] == nil)
        #expect(off["MULLION_CONFIG"] == nil && off["MULLION_ENABLE_NVEXT"] == nil)
        #expect(try environment("zzz") { $0.engine = .crossArch; $0.backend = .dxmt }["METALSHARP_CROSSARCHITECTURE"] == nil)
        #expect(try environment("genshin") { $0.engine = .crossArch }["METALSHARP_CROSSARCHITECTURE"] == nil)
    }

    /// Without it ZZZ drew every pixel itself there: only DLSS reaches MetalFX on these engines.
    @Test func theOtherEnginesUseDLSSAndRosettaFSR() {
        for engine in GameEngine.allCases {
            var settings = LaunchSettings.defaults(for: "zzz"); settings.engine = engine; settings.inGameOptions = ["22004": 2]
            #expect(LaunchResolver.gameGraphicsRequest("zzz", settings: settings)?.dlss == (engine != .rosetta))
            settings.directX12 = false
            #expect(LaunchResolver.gameGraphicsRequest("zzz", settings: settings)?.dlss == nil)
        }
        #expect(LaunchResolver.usesDLSS("genshin", settings: .defaults(for: "genshin")) == nil)
    }

    /// ZZZ froze at login: its browser quit over the options MetalSharp Wine adds when chrome_elf.dll is beside it.
    @Test func theLoginBrowsersMarkerMovesForTheOtherEngines() throws {
        let recipe = try #require(Recipes.recipe(for: "zzz")), marker = "ZenlessZoneZero_Data/Plugins/x86_64/chrome_elf.dll"
        for engine in GameEngine.allCases {
            var settings = LaunchSettings.defaults(for: "zzz"); settings.engine = engine
            let launch = try LaunchResolver.resolve(recipe: recipe, settings: settings, installRoot: URL(fileURLWithPath: "/Games/x"),
                prefix: URL(fileURLWithPath: "/Prefixes/x"), wineBinary: URL(fileURLWithPath: "/wine"), proxyPort: 1,
                componentRoots: [.steamShim: URL(fileURLWithPath: "/shim")], baseEnvironment: [:])
            #expect(launch.hidden.contains { $0.description == marker } == (engine != .rosetta))
            #expect(launch.preparation.browserMarker?.path == (engine == .rosetta ? nil : "/Games/x/\(marker)"))
            #expect(!launch.copyIfPresent.contains { $0.toSystem32 == "chrome_elf.dll" })
            #expect(launch.hidden.count == recipe.hidden.count + (engine == .rosetta ? 0 : 1))
        }
    }

    @Test func theChoiceIsSavedAndOlderSettingsStayOnRosetta() throws {
        var settings = LaunchSettings.defaults(for: "zzz"); settings.engine = .crossArch
        #expect(try JSONDecoder().decode(LaunchSettings.self, from: JSONEncoder().encode(settings)) == settings)
        let old = Data(#"{"backend":"d3dmetal","retina":false,"frameLimit":60,"directX12":true,"compatibilityPatches":true,"crossArch":true}"#.utf8)
        #expect(try JSONDecoder().decode(LaunchSettings.self, from: old).engine == .rosetta)
    }

    @Test func theAppNeedsItsSignatureAndNamesItsVersion() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("crossarch-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(CrossArch.app(in: [folder], isTrusted: { _ in true }) == nil)
        let contents = folder.appendingPathComponent("\(CrossArch.appName)/Contents"), code = contents.appendingPathComponent("MacOS")
        try FileManager.default.createDirectory(at: code, withIntermediateDirectories: true)
        for name in ["wine", "wineserver"] {
            try Data("#!/bin/sh\n".utf8).write(to: code.appendingPathComponent(name))
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: code.appendingPathComponent(name).path)
        }
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleShortVersionString": "17.0"], format: .xml, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
        #expect(CrossArch.app(in: [folder]) == nil)
        #expect(throws: LauncherError.self) { try CrossArch.bundle(in: [folder]) }
        let bundle = try CrossArch.bundle(in: [folder], isTrusted: { _ in true })
        #expect(bundle.id.rawValue == "crossarch-metalsharp17.0" && bundle.wineBinary.path == code.appendingPathComponent("wine").path)
    }
}
