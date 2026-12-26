// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore
import RuntimeManager

public struct LaunchComponentCopy: Equatable, Sendable {
    public let root: URL
    public let source: SafeRelativePath
    public let toSystem32: String
}

public struct ResolvedFpsInjector: Equatable, Sendable {
    public let executable: URL
    public let arguments: [String]
    public let environment: [String: String]
    public let currentDirectory: URL
}

public struct ResolvedLaunch: Equatable, Sendable {
    public let executable: URL
    public let arguments: [String]
    public let environment: [String: String]
    public let currentDirectory: URL
    public let hidden: [SafeRelativePath]
    public let copyIfPresent: [(source: SafeRelativePath, toSystem32: String)]
    public let blockedHosts: [String]
    public let preparation: PreparationRequest
    public let requiredComponents: [ComponentKind]
    public let componentCopies: [LaunchComponentCopy]
    public let displayFallback: Bool
    public let fpsInjector: ResolvedFpsInjector?

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.executable == rhs.executable && lhs.arguments == rhs.arguments && lhs.environment == rhs.environment
            && lhs.currentDirectory == rhs.currentDirectory && lhs.hidden == rhs.hidden
            && lhs.copyIfPresent.elementsEqual(rhs.copyIfPresent, by: { $0.source == $1.source && $0.toSystem32 == $1.toSystem32 })
            && lhs.blockedHosts == rhs.blockedHosts && lhs.preparation == rhs.preparation && lhs.requiredComponents == rhs.requiredComponents
            && lhs.componentCopies == rhs.componentCopies && lhs.displayFallback == rhs.displayFallback && lhs.fpsInjector == rhs.fpsInjector
    }
}

public enum LaunchResolver {
    /// Both editions store graphics settings under their own registry key (see `StarRailFrameRate`).
    public static func offersStarRailUnlock(_ game: String) -> Bool { GameDefinition.find(game)?.family == .starrail }

    public static func offersSurroundSound(_ game: String, backend: RuntimeBackend, runtimeBundleID: String?) -> Bool {
        SurroundAudio.applies(game: game, backend: backend, bundleID: runtimeBundleID)
    }

    /// Shared with setup availability; checking requirements never needs component files.
    public static func requiredComponents(recipe: LaunchRecipe, settings: LaunchSettings, runtimeBundleID: String?) -> [ComponentKind] {
        var required: [ComponentKind] = []
        if settings.compatibilityPatches {
            switch recipe.wrapper { case .none: break; case .jadeite: required.append(.jadeite); case .steamShim: required.append(.steamShim) }
        }
        if Crypt32Fix.applies(game: recipe.game, backend: settings.backend, bundleID: runtimeBundleID) { required.append(.crypt32Fix) }
        if settings.surroundSound && offersSurroundSound(recipe.game, backend: settings.backend, runtimeBundleID: runtimeBundleID) {
            required.append(.surroundAudio)
        }
        if settings.unlockFPS && GenshinFps.applies(to: recipe.game) { required.append(.genshinFps) }
        return required
    }
    public static func resolve(recipe: LaunchRecipe, settings: LaunchSettings, installRoot: URL, prefix: URL,
        wineBinary: URL, proxyPort: UInt16, componentRoots: [ComponentKind: URL], baseEnvironment: [String: String],
        runtimeBundleID: String? = nil, displays: [String] = [], refreshRates: [Double?] = [], displaySizes: [DisplaySize?] = [],
        gameModeRuntime: GameModeRuntime? = nil, gameModeEnabled: Bool = true,
        genshinFpsRiskAcknowledged: Bool = false, crossOverRoot: URL? = nil, dualSenseAsXInput: Bool = false) throws -> ResolvedLaunch {
        guard Recipes.recipe(for: recipe.game) != nil else { throw LauncherError.io("Unknown launch game: \(recipe.game)") }
        try settings.validate(for: recipe.game)
        for url in [installRoot, prefix, wineBinary] { try validateLocalURL(url) }

        let surroundRequested = settings.surroundSound && offersSurroundSound(recipe.game, backend: settings.backend, runtimeBundleID: runtimeBundleID)
        let module = componentRoots[.surroundAudio].map { SurroundAudio.modulePath.resolved(against: $0) }
        let surroundActive = surroundRequested && module != nil && gameModeRuntime?.gameID == recipe.game && gameModeRuntime?.surroundModule == module
        let helper = (gameModeEnabled || surroundActive || gameModeRuntime?.discordDetection == true) ? gameModeRuntime : nil
        if let helper {
            guard helper.gameID == recipe.game, helper.runtimeProfileID == nil || helper.runtimeProfileID == runtimeBundleID else {
                throw LauncherError.io("Game Mode compatibility profile does not match the selected runtime")
            }
            try validateLocalURL(helper.wineBinary)
            try validateLocalURL(helper.wineserver)
        }
        let gamePath = WinePath.windowsPath(for: recipe.executable.resolved(against: installRoot))
        var arguments = [gamePath]
        let requiredComponents = requiredComponents(recipe: recipe, settings: settings, runtimeBundleID: runtimeBundleID)
        for kind in requiredComponents { _ = try requiredRoot(kind, in: componentRoots) }
        var componentCopies: [LaunchComponentCopy] = []
        var steamShim: URL?
        if settings.compatibilityPatches {
            switch recipe.wrapper {
            case .none: break
            case .jadeite:
                let root = try requiredRoot(.jadeite, in: componentRoots)
                arguments.insert(WinePath.windowsPath(for: root.appendingPathComponent("jadeite.exe")), at: 0)
            case .steamShim:
                steamShim = try requiredRoot(.steamShim, in: componentRoots)
                arguments.insert(#"C:\windows\system32\steam.exe"#, at: 0)
            }
        }
        var displayFallback = false
        var refreshRate: Double?
        var resolution: GameResolution?
        if !displays.isEmpty {
            let selected = settings.display.flatMap { choice in
                displays.firstIndex { $0.caseInsensitiveCompare(choice.id) == .orderedSame }
            }
            displayFallback = settings.display != nil && selected == nil
            arguments.append(contentsOf: ["-monitor", String((selected ?? 0) + 1)])
            if displaySizes.indices.contains(selected ?? 0) { resolution = Self.resolution(settings, display: displaySizes[selected ?? 0]) }
            refreshRate = refreshRates.indices.contains(selected ?? 0) ? refreshRates[selected ?? 0] : nil
        }
        if let resolution {
            arguments.append(contentsOf: ["-screen-width", String(resolution.width), "-screen-height", String(resolution.height)])
        }
        if recipe.supportsDirectX12 && settings.directX12 && settings.backend == .d3dmetal {
            arguments.append("-use-d3d12")
        }
        if settings.compatibilityPatches, case .jadeite = recipe.wrapper, arguments.count > 2 {
            // Jadeite reserves argv[2] for a launcher. "--" selects explorer.exe
            // and forwards the remaining arguments to the game's command line.
            arguments.insert("--", at: 2)
        }

        let basics: Set<String> = ["HOME", "USER", "LOGNAME", "TMPDIR", "LANG"]
        var environment = baseEnvironment.filter { basics.contains($0.key) || $0.key.hasPrefix("LC_") }
        environment["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin"
        environment["WINEPREFIX"] = prefix.path
        if let helper {
            environment["WINELOADER"] = helper.loader.path
            // ntdll's default server search derives bin from lib, whereas this
            // application uses MacOS. Keep child/server routes in the same mirror.
            environment["WINESERVER"] = helper.wineserver.path
        }
        environment["WINEDLLOVERRIDES"] = ""
        if requiredComponents.contains(.crypt32Fix) {
            environment["WINEDLLOVERRIDES"] = "crypt32=n,b"
            componentCopies.append(LaunchComponentCopy(root: try requiredRoot(.crypt32Fix, in: componentRoots),
                source: try SafeRelativePath("x86_64-windows/crypt32.dll"), toSystem32: "crypt32.dll"))
        }
        if surroundActive { environment["MACGACHA_SURROUND"] = "1" }
        environment["WINEDEBUG"] = "fixme-all"
        let proxy = "http://127.0.0.1:\(proxyPort)"
        for key in ["HTTP_PROXY", "HTTPS_PROXY", "http_proxy", "https_proxy"] { environment[key] = proxy }
        if settings.compatibilityPatches && recipe.timeoutFix { environment["WINE_ENABLE_TIMEOUT_FIX"] = "1" }
        if settings.metalHUD { environment["MTL_HUD_ENABLED"] = "1" }
        // CrossOver's Mac driver rounds the game's Dock icon with ../../Resources/app-icon-roundrect-mask.png
        // relative to this folder, and leaves the icon square without it. Other Wine builds ignore the variable.
        if let crossOverRoot { environment["CX_ROOT"] = crossOverRoot.path }

        let engine = settings.engine(for: recipe.game)
        let marker = engine == .rosetta || !settings.compatibilityPatches ? nil : GameDefinition.find(recipe.game).flatMap(CrossArch.browserMarker)
        let dxmt = settings.backend == .dxmt, starRail = GameDefinition.find(recipe.game)?.family == .starrail
        let frameLimit = settings.frameLimit.flatMap { FrameLimitPolicy.applies(limit: $0, refreshRate: refreshRate) ? $0 : nil }
        switch settings.backend {
        case .d3dmetal:
            if engine != .rosetta { environment.merge(CrossArch.environment(engine, frameLimit: frameLimit)) { $1 } } else {
                environment["WINEESYNC"] = "1"
                if let limit = frameLimit { environment["D3DM_MAX_FPS"] = String(limit) }
            }
        case .dxmt:
            environment["WINEMSYNC"] = "1"
            environment["GST_PLUGIN_FEATURE_RANK"] = "atdec:MAX,avdec_h264:MAX"
            var config: [String] = []
            if let limit = frameLimit { config.append("d3d11.preferredMaxFrameRate=\(limit)") }
            if starRail {
                config.append(contentsOf: ["dxgi.customVendorId=10de", "dxgi.customDeviceId=2684"])
                environment["DXMT_ENABLE_NVEXT"] = "1"
            }
            if !config.isEmpty { environment["DXMT_CONFIG"] = config.joined(separator: ";") }
        }
        let executable = helper?.wineBinary ?? wineBinary
        let fpsInjector: ResolvedFpsInjector?
        if settings.unlockFPS, GenshinFps.applies(to: recipe.game), genshinFpsRiskAcknowledged {
            let root = try requiredRoot(.genshinFps, in: componentRoots)
            fpsInjector = ResolvedFpsInjector(executable: executable,
                arguments: [WinePath.windowsPath(for: GenshinFps.injectorPath.resolved(against: root)), "--target", String(settings.unlockTarget)],
                environment: environment, currentDirectory: root)
        } else { fpsInjector = nil }
        return ResolvedLaunch(executable: executable, arguments: arguments, environment: environment,
            currentDirectory: installRoot, hidden: settings.compatibilityPatches ? recipe.hidden + [marker].compactMap { $0 } : [],
            copyIfPresent: settings.compatibilityPatches ? recipe.copyIfPresent : [],
            blockedHosts: settings.compatibilityPatches ? recipe.blockedHosts : [],
            preparation: PreparationRequest(retina: settings.retina, steamShim: steamShim,
                dxmtExtras: dxmt ? (["winemetal.dll"] + (starRail ? ["nvngx.dll"] : [])) : [], nvidiaKeys: dxmt && starRail,
                crypt32Native: requiredComponents.contains(.crypt32Fix),
                starRailFrameRate: offersStarRailUnlock(recipe.game) ? (settings.unlockFPS ? .unlock120 : .restore) : nil,
                starRailRegion: starRail ? (GameDefinition.find(recipe.game)?.region ?? .global) : .global,
                windowsVersion: [GameFamily.genshin, .zzz, .petitPlanet].contains(GameDefinition.find(recipe.game)?.family ?? .starrail) ? .win11 : nil,
                dualSenseAsXInput: dualSenseAsXInput, gameGraphics: gameGraphicsRequest(recipe.game, settings: settings, resolution: resolution, installRoot: installRoot),
                gameData: GameDefinition.find(recipe.game).map {
                    GameDataTransferRequest(gameID: $0.id, product: $0.unityLogProductName, installRoot: installRoot,
                        albumDataDirectory: $0.family == .petitPlanet ? "PetitPlanet_Data/Persistent/PhData" : nil)
                }, browserMarker: marker?.resolved(against: installRoot)),
            requiredComponents: requiredComponents, componentCopies: componentCopies, displayFallback: displayFallback, fpsInjector: fpsInjector)
    }

    /// Which of the game's own settings Gachapon can set: graphics for Genshin, Star Rail and ZZZ,
    /// fullscreen for every game.
    public static func gameGraphicsSettings(_ game: String) -> GameGraphicsRequest.Settings? {
        switch GameDefinition.find(game)?.family {
        case .genshin: .genshin
        case .starrail: .starRail
        case .zzz: .zenless
        case nil: nil
        default: .screenOnly
        }
    }

    /// Whether ZZZ's super resolution runs with these settings: D3DMetal turns FSR into MetalFX for its DirectX 12 renderer.
    public static func supportsUpscaler(_ game: String, settings: LaunchSettings) -> Bool {
        gameGraphicsSettings(game) == .zenless && settings.backend == .d3dmetal && settings.directX12
    }

    /// The single in-game choices the next launch sets: super resolution and frame
    /// generation only where they run.
    public static func inGameOptions(_ game: String, settings: LaunchSettings) -> [String: Int]? {
        supportsUpscaler(game, settings: settings) ? settings.inGameOptions
            : settings.inGameOptions?.filter { ZenlessGraphics.Entry(rawValue: $0.key)?.isSeparate != true }
    }

    /// Which kind of super resolution and frame generation reaches MetalFX: DLSS on the other engines, FSR on Rosetta;
    /// nil where neither does.
    public static func usesDLSS(_ game: String, settings: LaunchSettings) -> Bool? {
        supportsUpscaler(game, settings: settings) ? settings.engine(for: game) != .rosetta : nil
    }

    /// The size the game renders at: a share of what the display shows it (points, or pixels with
    /// Retina), in even numbers. A windowed game keeps its own size.
    package static func resolution(_ settings: LaunchSettings, display: DisplaySize?) -> GameResolution? {
        guard let scale = settings.resolutionScale, settings.fullscreen != false, let display else { return nil }
        let (width, height) = settings.retina ? (display.pixelWidth, display.pixelHeight) : (display.width, display.height)
        return GameResolution(width: width * scale / 200 * 2, height: height * scale / 200 * 2)
    }

    package static func gameGraphicsRequest(_ game: String, settings: LaunchSettings, resolution: GameResolution? = nil,
        installRoot: URL? = nil) -> GameGraphicsRequest? {
        guard let kind = gameGraphicsSettings(game), let definition = GameDefinition.find(game) else { return nil }
        return GameGraphicsRequest(registryKey: definition.registryKey, settings: kind,
            level: kind == .screenOnly ? nil : settings.gameGraphics, fullscreen: settings.fullscreen, resolution: resolution,
            gameID: kind == .zenless ? game : nil, dataFolder: kind == .zenless ? installRoot?.appendingPathComponent(definition.dataDirectoryName) : nil,
            options: inGameOptions(game, settings: settings) ?? [:], dlss: usesDLSS(game, settings: settings))
    }

    private static func requiredRoot(_ kind: ComponentKind, in roots: [ComponentKind: URL]) throws -> URL {
        guard let root = roots[kind] else { throw LauncherError.io("Missing required component: \(kind.rawValue)") }
        try validateLocalURL(root)
        return root
    }

    private static func validateLocalURL(_ url: URL) throws {
        guard url.isFileURL, url.path.hasPrefix("/"), !url.path.utf8.contains(0),
            url.host == nil || url.host == "" || url.host == "localhost" else { throw LauncherError.unsafePath(url.absoluteString) }
    }
}
