// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
import LauncherCore
import RuntimeManager
import Launch

private let installRoot = URL(fileURLWithPath: "/Users/x/Games/Gachapon/Honkai: Star Rail", isDirectory: true)
private let prefix = URL(fileURLWithPath: "/Prefixes/game-bundle", isDirectory: true)
private let wine = URL(fileURLWithPath: "/Runtimes/bundle/bin/wine")
private let roots: [ComponentKind: URL] = [.jadeite: URL(fileURLWithPath: "/Components/jadeite 4.1.0"),
    .steamShim: URL(fileURLWithPath: "/Components/steam-shim"), .genshinFps: URL(fileURLWithPath: "/Components/genshin-fps")]

private func resolve(_ game: String, settings: LaunchSettings? = nil, components: [ComponentKind: URL] = roots,
    base: [String: String] = [:]) throws -> ResolvedLaunch {
    try LaunchResolver.resolve(recipe: #require(Recipes.recipe(for: game)), settings: settings ?? .defaults(for: game),
        installRoot: installRoot, prefix: prefix, wineBinary: wine, proxyPort: 12345,
        componentRoots: components, baseEnvironment: base)
}

@Test func genshinDefaultsD3DMetal() throws {
    let value = try resolve("genshin")
    #expect(value.executable == wine)
    #expect(value.currentDirectory == installRoot)
    #expect(value.arguments == [#"C:\windows\system32\steam.exe"#, #"Z:\Users\x\Games\Gachapon\Honkai: Star Rail\GenshinImpact.exe"#])
    #expect(value.environment == ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "WINEPREFIX": prefix.path,
        "D3DM_MAX_FPS": "60", "WINE_ENABLE_TIMEOUT_FIX": "1", "WINEESYNC": "1", "WINEDLLOVERRIDES": "", "WINEDEBUG": "fixme-all",
        "HTTP_PROXY": "http://127.0.0.1:12345", "HTTPS_PROXY": "http://127.0.0.1:12345",
        "http_proxy": "http://127.0.0.1:12345", "https_proxy": "http://127.0.0.1:12345"])
    #expect(value.hidden.map(\.description) == ["GenshinImpact_Data/upload_crash.exe", "GenshinImpact_Data/Plugins/crashreport.exe", "GenshinImpact_Data/Plugins/vulkan-1.dll"])
    #expect(value.blockedHosts.isEmpty)
    #expect(value.copyIfPresent.count == 1)
    #expect(value.copyIfPresent.first?.source.description == "HoYoKProtect.sys")
    #expect(value.copyIfPresent.first?.toSystem32 == "HoYoKProtect.sys")
    #expect(value.requiredComponents == [.steamShim])
    #expect(value.preparation == PreparationRequest(retina: false, steamShim: roots[.steamShim], dxmtExtras: [], nvidiaKeys: false, windowsVersion: .win11,
        gameGraphics: GameGraphicsRequest(registryKey: "HKCU\\Software\\miHoYo\\Genshin Impact", settings: .genshin, level: nil, fullscreen: nil),
        gameData: GameDataTransferRequest(gameID: "genshin", product: "Genshin Impact", installRoot: installRoot, albumDataDirectory: nil)))
}

@Test(arguments: GameDefinition.all) func gameDataTransferIsScopedToEachEdition(game: GameDefinition) throws {
    let request = try #require(resolve(game.id).preparation.gameData)
    #expect(request.gameID == game.id && request.product == game.unityLogProductName && request.installRoot == installRoot)
    #expect(request.albumDataDirectory == (game.family == .petitPlanet ? "PetitPlanet_Data/Persistent/PhData" : nil))
}

@Test func gameSettingsFollowEachGamesOwnKey() throws {
    var settings = LaunchSettings.defaults(for: "starrail"); settings.gameGraphics = .low; settings.fullscreen = true
    #expect(LaunchResolver.gameGraphicsRequest("starrail", settings: settings) == GameGraphicsRequest(
        registryKey: "HKCU\\Software\\Cognosphere\\Star Rail", settings: .starRail, level: .low, fullscreen: true))
    // Games without known graphics settings only get the screen values.
    #expect(LaunchResolver.gameGraphicsRequest("zzz-cn", settings: settings) == GameGraphicsRequest(
        registryKey: "HKCU\\Software\\miHoYo\\绝区零", settings: .zenless, level: .low, fullscreen: true, gameID: "zzz-cn"))
    #expect(LaunchResolver.gameGraphicsRequest("petitplanet", settings: settings)?.settings == .screenOnly)
    #expect(try resolve("zzz").preparation.gameGraphics?.dataFolder == installRoot.appendingPathComponent("ZenlessZoneZero_Data"))
    let data = try JSONEncoder().encode(settings)
    #expect(try JSONDecoder().decode(LaunchSettings.self, from: data) == settings)
}

@Test(arguments: ["genshin", "starrail", "zzz"], [RuntimeBackend.dxmt, .d3dmetal]) func metalHUDIsOptIn(game: String, backend: RuntimeBackend) throws {
    var settings = LaunchSettings.defaults(for: game)
    settings.backend = backend
    #expect(try resolve(game, settings: settings).environment["MTL_HUD_ENABLED"] == nil)
    settings.metalHUD = true
    #expect(try resolve(game, settings: settings).environment["MTL_HUD_ENABLED"] == "1")
    // Settings saved before the option existed decode with it off.
    let old = Data(#"{"backend":"d3dmetal","retina":false,"frameLimit":60,"directX12":false,"compatibilityPatches":true}"#.utf8)
    #expect(try JSONDecoder().decode(LaunchSettings.self, from: old).metalHUD == false)
}

@Test func starRailDefaults() throws {
    let value = try resolve("starrail")
    #expect(value.arguments == [#"Z:\Components\jadeite 4.1.0\jadeite.exe"#, #"Z:\Users\x\Games\Gachapon\Honkai: Star Rail\StarRail.exe"#])
    #expect(value.blockedHosts == ["globaldp-prod-os01.starrails.com"])
    #expect(value.hidden.map(\.description) == ["StarRail_Data/Plugins/x86_64/crashreport.exe", "StarRail_Data/Plugins/x86_64/vulkan-1.dll"])
    #expect(value.environment["D3DM_MAX_FPS"] == "60")
    #expect(value.environment["WINE_ENABLE_TIMEOUT_FIX"] == nil)
    #expect(value.requiredComponents == [.jadeite])
    #expect(value.copyIfPresent.isEmpty)
}

@Test(arguments: [RuntimeBackend.d3dmetal, .dxmt]) func zzzDirectX12(backend: RuntimeBackend) throws {
    var settings = LaunchSettings.defaults(for: "zzz"); settings.backend = backend
    let value = try resolve("zzz", settings: settings)
    #expect(value.arguments == [#"C:\windows\system32\steam.exe"#, #"Z:\Users\x\Games\Gachapon\Honkai: Star Rail\ZenlessZoneZero.exe"#]
        + (backend == .d3dmetal ? ["-use-d3d12"] : []))
    #expect(value.environment["WINE_ENABLE_TIMEOUT_FIX"] == "1")
    #expect(value.hidden.map(\.description) == ["ZenlessZoneZero_Data/Plugins/x86_64/vulkan-1.dll"])
    #expect(value.copyIfPresent.first?.source.description == "HoYoKProtect.sys")
    #expect(value.blockedHosts.isEmpty)
    settings.directX12 = false
    #expect(try !resolve("zzz", settings: settings).arguments.contains("-use-d3d12"))
}

@Test(arguments: ["genshin", "starrail", "zzz"], [Int?.none, 30, 40, 60, 90, 120]) func dxmtFrameLimit(game: String, limit: Int?) throws {
    var settings = LaunchSettings.defaults(for: game); settings.backend = .dxmt; settings.frameLimit = limit; settings.retina = true
    let value = try resolve(game, settings: settings)
    let config = value.environment["DXMT_CONFIG"] ?? ""
    #expect(config.contains("d3d11.preferredMaxFrameRate=") == (limit != nil))
    if let limit { #expect(config.contains("d3d11.preferredMaxFrameRate=\(limit)")) }
    #expect(value.environment["D3DM_MAX_FPS"] == nil)
    #expect(value.environment["WINEESYNC"] == nil)
    #expect(value.environment["WINEMSYNC"] == "1")
    #expect(value.environment["GST_PLUGIN_FEATURE_RANK"] == "atdec:MAX,avdec_h264:MAX")
    #expect(value.preparation.retina)
    #expect(value.preparation.dxmtExtras == (game == "starrail" ? ["winemetal.dll", "nvngx.dll"] : ["winemetal.dll"]))
    #expect(value.preparation.nvidiaKeys == (game == "starrail"))
    #expect(value.environment["DXMT_ENABLE_NVEXT"] == (game == "starrail" ? "1" : nil))
    #expect(config.contains("dxgi.customVendorId=10de;dxgi.customDeviceId=2684") == (game == "starrail"))
}

@Test(arguments: ["genshin", "starrail", "zzz"], [RuntimeBackend.dxmt, .d3dmetal]) func patchesOffIsDirectLaunch(game: String, backend: RuntimeBackend) throws {
    var settings = LaunchSettings.defaults(for: game); settings.compatibilityPatches = false; settings.backend = backend; settings.frameLimit = 30
    let value = try resolve(game, settings: settings, components: [:])
    let exe = ["genshin": "GenshinImpact.exe", "starrail": "StarRail.exe", "zzz": "ZenlessZoneZero.exe"][game]!
    #expect(value.arguments == [WinePath.windowsPath(for: installRoot.appendingPathComponent(exe))]
        + (game == "zzz" && backend == .d3dmetal ? ["-use-d3d12"] : []))
    #expect(value.hidden.isEmpty && value.copyIfPresent.isEmpty && value.blockedHosts.isEmpty)
    #expect(value.environment["WINE_ENABLE_TIMEOUT_FIX"] == nil)
    #expect(value.requiredComponents.isEmpty && value.preparation.steamShim == nil)
    if backend == .d3dmetal { #expect(value.environment["D3DM_MAX_FPS"] == "30") }
    else { #expect(value.environment["DXMT_CONFIG"]?.contains("d3d11.preferredMaxFrameRate=30") == true) }
}

@Test(arguments: [RuntimeBackend.dxmt, .d3dmetal]) func environmentIsAllowlistedAndBackendExclusive(backend: RuntimeBackend) throws {
    let base = ["HOME": "/Users/x", "USER": "x", "LOGNAME": "x", "TMPDIR": "/tmp/private", "LANG": "en_US.UTF-8", "LC_ALL": "C", "LC_TIME": "ja_JP",
        "PATH": "/untrusted", "HTTP_PROXY": "bad", "HTTPS_PROXY": "bad", "http_proxy": "bad", "https_proxy": "bad",
        "ALL_PROXY": "bad", "all_proxy": "bad", "NO_PROXY": "*", "no_proxy": "*", "D3DM_EVIL": "bad", "D3DM_MAX_FPS": "999",
        "DXMT_EVIL": "bad", "DXMT_CONFIG": "bad", "DXMT_ENABLE_NVEXT": "bad", "WINEPREFIX": "bad", "WINEDEBUG": "bad", "WINEEVIL": "bad",
        "WINEMSYNC": "bad", "WINEESYNC": "bad", "WINEDLLOVERRIDES": "bad", "GST_PLUGIN_FEATURE_RANK": "bad", "SECRET": "bad"]
    var settings = LaunchSettings.defaults(for: "genshin"); settings.backend = backend
    let value = try resolve("genshin", settings: settings, base: base)
    let clean = try resolve("genshin", settings: settings)
    var expected = clean.environment
    for key in ["HOME", "USER", "LOGNAME", "TMPDIR", "LANG", "LC_ALL", "LC_TIME"] { expected[key] = base[key] }
    #expect(value.environment == expected)
    #expect(!value.environment.values.contains("bad"))
    if backend == .d3dmetal { #expect(!value.environment.keys.contains { $0.hasPrefix("DXMT_") }) }
    else { #expect(!value.environment.keys.contains { $0.hasPrefix("D3DM_") }) }
}

@Test func crossOverRootIsOptIn() throws {
    let recipe = try #require(Recipes.recipe(for: "zzz"))
    let value = try LaunchResolver.resolve(recipe: recipe, settings: .defaults(for: "zzz"), installRoot: installRoot, prefix: prefix,
        wineBinary: wine, proxyPort: 12345, componentRoots: roots, baseEnvironment: ["CX_ROOT": "bad"],
        crossOverRoot: URL(fileURLWithPath: "/App/Contents/SharedSupport/CrossOver"))
    #expect(value.environment["CX_ROOT"] == "/App/Contents/SharedSupport/CrossOver")
    #expect(try resolve("zzz", base: ["CX_ROOT": "bad"]).environment["CX_ROOT"] == nil)
}

@Test(arguments: ["genshin", "starrail", "zzz"]) func missingRequiredComponentThrows(game: String) throws {
    let kind = game == "starrail" ? "jadeite" : "steamShim"
    #expect(throws: LauncherError.io("Missing required component: \(kind)")) { try resolve(game, components: [:]) }
}

@Test(arguments: [0, -1, 59, 144]) func invalidFrameLimitThrows(limit: Int) throws {
    var settings = LaunchSettings.defaults(for: "genshin"); settings.frameLimit = limit
    #expect(throws: LauncherError.io("Frame limit must be Off, 30, 40, 60, 90 or 120")) { try resolve("genshin", settings: settings) }
}

@Test func unknownGameThrows() throws {
    #expect(Recipes.recipe(for: "unknown") == nil)
    let recipe = LaunchRecipe(game: "unknown", recipeVersion: 1, verifiedBuilds: [], executable: try SafeRelativePath("game.exe"),
        wrapper: .none, blockedHosts: [], hidden: [], copyIfPresent: [], timeoutFix: false, supportsDirectX12: false)
    #expect(throws: LauncherError.io("Unknown launch game: unknown")) {
        try LaunchResolver.resolve(recipe: recipe, settings: .defaults(for: "unknown"), installRoot: installRoot,
            prefix: prefix, wineBinary: wine, proxyPort: 1, componentRoots: [:], baseEnvironment: [:])
    }
}

@Test func recipeVersionsAndVerifiedBuildsMatchSpec() throws {
    #expect(try #require(Recipes.recipe(for: "genshin")).verifiedBuilds == ["7.1.0"])
    #expect(try #require(Recipes.recipe(for: "starrail")).verifiedBuilds == ["4.6.0"])
    #expect(try #require(Recipes.recipe(for: "zzz")).verifiedBuilds == ["3.3.0"])
    for game in ["genshin", "starrail", "zzz"] { #expect(try #require(Recipes.recipe(for: game)).recipeVersion == 1) }
}

@Test func d3dmetalFrameLimitOffOmitsVariable() throws {
    var settings = LaunchSettings.defaults(for: "genshin"); settings.frameLimit = nil
    #expect(try resolve("genshin", settings: settings).environment["D3DM_MAX_FPS"] == nil)
}

@Test func gameModeUsesMirroredWrapperLoaderAndServerOnlyWhenEnabled() throws {
    let root = URL(fileURLWithPath: "/Runtimes/GameMode/bundle/MacGacha Game.app/Contents")
    let helper = GameModeRuntime(game: GameDefinition.find("starrail")!, root: root, wineBinary: root.appendingPathComponent("MacOS/wine-wrapper"), wineserver: root.appendingPathComponent("bin/wineserver"))
    let recipe = try #require(Recipes.recipe(for: "starrail"))
    for enabled in [true, false] {
        let result = try LaunchResolver.resolve(recipe: recipe, settings: .defaults(for: "starrail"), installRoot: installRoot,
            prefix: prefix, wineBinary: wine, proxyPort: 1, componentRoots: roots, baseEnvironment: ["WINELOADER": "/inherited/bad"],
            gameModeRuntime: helper, gameModeEnabled: enabled)
        #expect(result.executable == (enabled ? helper.wineBinary : wine))
        #expect(result.environment["WINELOADER"] == (enabled ? helper.loader.path : nil))
        #expect(result.environment["WINESERVER"] == (enabled ? helper.wineserver.path : nil))
        #expect(result.arguments == [WinePath.windowsPath(for: roots[.jadeite]!.appendingPathComponent("jadeite.exe")),
            WinePath.windowsPath(for: installRoot.appendingPathComponent("StarRail.exe"))])
    }
    #expect(try resolve("starrail").environment["WINELOADER"] == nil)
}

@Test(arguments: [false, true])
func starRailUnlockRequestsOneTwenty(patches: Bool) throws {
    let game = "starrail"
    var settings = LaunchSettings.defaults(for: game); settings.unlockFPS = true; settings.compatibilityPatches = patches
    let value = try resolve(game, settings: settings)
    #expect(value.preparation.starRailFrameRate == .unlock120)
    #expect(value.preparation.starRailRegion == GameDefinition.find(game)?.region)
}
@Test func starRailOffRequestsRestore() throws {
    let game = "starrail"
    #expect(try resolve(game).preparation.starRailFrameRate == .restore)
    var settings = LaunchSettings.defaults(for: game); settings.unlockFPS = true; settings.unlockTarget = 90
    #expect(throws: LauncherError.self) { try resolve(game, settings: settings) }
}
@Test(arguments: [false, true], [RuntimeBackend.d3dmetal, .dxmt])
func chinaStarRailPreparesFrameRateWithItsOwnKey(unlock: Bool, backend: RuntimeBackend) throws {
    var settings = LaunchSettings.defaults(for: "starrail-cn"); settings.unlockFPS = unlock; settings.backend = backend
    let preparation = try resolve("starrail-cn", settings: settings).preparation
    #expect(preparation.starRailFrameRate == (unlock ? .unlock120 : .restore))
    #expect(preparation.starRailRegion == .mainlandChina)
    #expect(try resolve("starrail").preparation.starRailRegion == .global)
}
@Test(arguments: [("starrail", true), ("starrail-cn", true), ("genshin", false), ("genshin-cn", false),
    ("zzz", false), ("zzz-cn", false), ("unknown", false)])
func starRailUnlockEligibilityCoversBothEditions(game: String, offered: Bool) {
    #expect(LaunchResolver.offersStarRailUnlock(game) == offered)
}
@Test(arguments: ["genshin", "genshin-cn", "zzz", "zzz-cn"], [false, true])
func genshinAndZZZNeverTouchStarRailValue(game: String, unlock: Bool) throws {
    var settings = LaunchSettings.defaults(for: game); settings.unlockFPS = unlock
    #expect(try resolve(game, settings: settings).preparation.starRailFrameRate == nil)
}
@Test(arguments: [RuntimeBackend.d3dmetal, .dxmt]) func ninetyFrameLimitReachesBackend(backend: RuntimeBackend) throws {
    var settings = LaunchSettings.defaults(for: "starrail"); settings.backend = backend; settings.frameLimit = 90
    let value = try resolve("starrail", settings: settings)
    if backend == .d3dmetal { #expect(value.environment["D3DM_MAX_FPS"] == "90") }
    else { #expect(value.environment["DXMT_CONFIG"]?.contains("d3d11.preferredMaxFrameRate=90") == true) }
}

@Test(arguments: ["genshin", "zzz", "starrail", "genshin-cn", "zzz-cn", "starrail-cn"], [RuntimeBackend.d3dmetal, .dxmt])
func windows11ProfileIsScopedAndIndependentOfPatches(game: String, backend: RuntimeBackend) throws {
    for patches in [false, true] {
        var settings = LaunchSettings.defaults(for: game)
        settings.backend = backend
        settings.compatibilityPatches = patches
        var components = roots
        components[.crypt32Fix] = URL(fileURLWithPath: "/Components/crypt32")
        let value = try resolve(game, settings: settings, components: components)
        #expect(value.preparation.windowsVersion == (["genshin", "zzz", "genshin-cn", "zzz-cn"].contains(game) ? .win11 : nil))
    }
}

@Test func dualSenseAsXInputFlowsIntoPreparation() throws {
    #expect(try resolve("zzz").preparation.dualSenseAsXInput == false)
    let value = try LaunchResolver.resolve(recipe: #require(Recipes.recipe(for: "zzz")),
        settings: .defaults(for: "zzz"), installRoot: installRoot, prefix: prefix, wineBinary: wine,
        proxyPort: 12345, componentRoots: roots, baseEnvironment: [:], dualSenseAsXInput: true)
    #expect(value.preparation.dualSenseAsXInput)
}

@Test func frameLimitPolicyDividesRefresh() {
    #expect(FrameLimitPolicy.applies(limit: 60, refreshRate: 120))
    #expect(FrameLimitPolicy.applies(limit: 60, refreshRate: 59.94))
    #expect(!FrameLimitPolicy.applies(limit: 60, refreshRate: 144))
    #expect(FrameLimitPolicy.applies(limit: 60, refreshRate: nil))
}

@Test func frameLimitLeftToTheGameWhenTheDisplayRefreshDoesNotDivide() throws {
    func environment(_ backend: RuntimeBackend, refresh: Double?) throws -> [String: String] {
        var settings = LaunchSettings.defaults(for: "genshin")
        settings.backend = backend
        return try LaunchResolver.resolve(recipe: #require(Recipes.recipe(for: "genshin")), settings: settings,
            installRoot: installRoot, prefix: prefix, wineBinary: wine, proxyPort: 12345, componentRoots: roots,
            baseEnvironment: [:], displays: ["MAIN"], refreshRates: [refresh]).environment
    }
    #expect(try environment(.d3dmetal, refresh: 120)["D3DM_MAX_FPS"] == "60")
    #expect(try environment(.d3dmetal, refresh: 144)["D3DM_MAX_FPS"] == nil)
    #expect(try environment(.d3dmetal, refresh: nil)["D3DM_MAX_FPS"] == "60")
    #expect(try environment(.dxmt, refresh: 144)["DXMT_CONFIG"]?.contains("preferredMaxFrameRate") != true)
    #expect(try environment(.dxmt, refresh: 120)["DXMT_CONFIG"]?.contains("preferredMaxFrameRate=60") == true)
}

@Test func resolutionScaleSetsAnEvenShareOfTheDisplayOnlyInFullscreen() throws {
    let size = DisplaySize(width: 1728, height: 1117, pixelWidth: 3456, pixelHeight: 2234)
    func launch(_ change: (inout LaunchSettings) -> Void) throws -> ResolvedLaunch {
        var settings = LaunchSettings.defaults(for: "zzz"); change(&settings)
        return try LaunchResolver.resolve(recipe: #require(Recipes.recipe(for: "zzz")), settings: settings,
            installRoot: installRoot, prefix: prefix, wineBinary: wine, proxyPort: 12345, componentRoots: roots,
            baseEnvironment: [:], displays: ["MAIN"], displaySizes: [size])
    }
    #expect(try !launch { _ in }.arguments.contains("-screen-width"))
    let scaled = try launch { $0.resolutionScale = 80 }
    #expect(Array(scaled.arguments.suffix(7)) == ["-monitor", "1", "-screen-width", "1382", "-screen-height", "892", "-use-d3d12"])
    #expect(scaled.preparation.gameGraphics?.resolution == GameResolution(width: 1382, height: 892))
    #expect(try launch { $0.resolutionScale = 80; $0.retina = true }.preparation.gameGraphics?.resolution == GameResolution(width: 2764, height: 1786))
    #expect(try launch { $0.resolutionScale = 80; $0.fullscreen = false }.preparation.gameGraphics?.resolution == nil)
    var saved = LaunchSettings.defaults(for: "zzz"); saved.resolutionScale = 70
    #expect(try JSONDecoder().decode(LaunchSettings.self, from: JSONEncoder().encode(saved)).resolutionScale == 70)
    saved.inGameOptions = ["10": 1]
    #expect(try JSONDecoder().decode(LaunchSettings.self, from: JSONEncoder().encode(saved)) == saved && saved.graphicsLabel == "custom")
    #expect(LaunchResolver.gameGraphicsRequest("zzz", settings: saved)?.options == ["10": 1])
    saved.inGameOptions = ["10": 1, "22004": 2]; saved.backend = .d3dmetal; saved.directX12 = true
    try saved.validate()
    #expect(LaunchResolver.gameGraphicsRequest("zzz", settings: saved)?.options == ["10": 1, "22004": 2])
    saved.directX12 = false
    #expect(LaunchResolver.gameGraphicsRequest("zzz", settings: saved)?.options == ["10": 1])
    for unknown in [["10": 3], ["10": -1], ["3": 0], ["110": 1], ["22006": 1]] {
        saved.inGameOptions = unknown
        #expect(throws: LauncherError.self) { try saved.validate(for: "zzz") }
    }
    // Every game takes only its own entries.
    saved.inGameOptions = ["3": 0, "17": 4]
    try saved.validate(for: "genshin")
    #expect(throws: LauncherError.self) { try saved.validate(for: "starrail") }
    #expect(LaunchResolver.gameGraphicsRequest("genshin", settings: saved)?.options == ["3": 0, "17": 4])
    saved.inGameOptions = nil
    saved.resolutionScale = 75
    #expect(throws: LauncherError.self) { try saved.validate() }
}
