// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Synchronization
import Testing
import LauncherCore
import Launch
import TestSupport
@testable import RuntimeManager

private final class CountingRegistration: GameModeRegistering, Sendable {
    let calls = Mutex(0)
    func register(_ app: URL) throws { calls.withLock { $0 += 1 } }
}

/// Discord on macOS matches a running app's bundle path against the game's executable from its
/// detectable-games list ("games/starrail.exe"); a helper ending in `.app` never matches.
@Suite(.timeLimit(.minutes(1))) struct GameModeDiscordTests {
    @Test(arguments: [("genshin", "genshin/GenshinImpact.exe"), ("genshin-cn", "genshin-cn/GenshinImpact.exe"),
        ("starrail", "starrail/Games/StarRail.exe"), ("zzz", "zzz/ZenlessZoneZero Game/ZenlessZoneZero.exe"),
        ("petitplanet", "petitplanet/PetitPlanet.exe")])
    func discordHelperEndsWithDiscordsExecutablePathWithoutGameMode(gameID: String, suffix: String) async throws {
        let f = try BundleFixture(), bundle = try await gameModeTestBundle(f)
        let registration = CountingRegistration(), paths = f.store.paths, ids = f.bundle.components.map(\.rawValue)
        let manager = GameModeHelper(paths: paths, icons: try FixedGameModeIcon(), registration: registration)
        let game = GameDefinition.find(gameID)!
        let helper = try await manager.prepare(bundle: bundle, game: game, componentIDs: ids,
            options: GameModeOptions(gameModeEnabled: true, discordDetection: true))
        #expect(helper.root.path.hasSuffix("/GameMode/\(f.bundle.id)/\(suffix)/Contents"))
        #expect(helper.discordDetection && !helper.gameModeEnabled)
        // Launch Services rejects bundles without `.app` (kLSNotAnApplicationErr), so none is attempted.
        #expect(registration.calls.withLock { $0 } == 0)
        let fs = try ContainedFileSystem(root: paths.root)
        let root = try RuntimeJSONFile.relativePath(helper.root, root: paths.root)
        let plist = try #require(try PropertyListSerialization.propertyList(from: fs.readFile(at: SafeRelativePath("\(root)/Info.plist"), maxBytes: 16384), format: nil) as? [String: Any])
        #expect(plist["LSSupportsGameMode"] as? Bool == false)
        try await manager.validate(helper, bundle: bundle)
        // The Game Mode helper is independent and still registered.
        let normal = try await manager.prepare(bundle: bundle, game: game, componentIDs: ids)
        #expect(normal.root.path.hasSuffix("/\(gameID)/\(gameID).app/Contents") && normal.gameModeEnabled && !normal.discordDetection)
        #expect(registration.calls.withLock { $0 } == 1)
        try await manager.validate(helper, bundle: bundle)
        try await manager.validate(normal, bundle: bundle)
    }

    @Test func discordHelperIsReclaimedWithItsRetiredRuntime() async throws {
        let f = try BundleFixture(), bundle = try await gameModeTestBundle(f)
        let store = f.store, paths = store.paths, bundleID = f.bundle.id
        let manager = GameModeHelper(paths: paths, icons: try FixedGameModeIcon(), registration: CountingRegistration())
        _ = try await manager.prepare(bundle: bundle, game: GameDefinition.find("starrail")!, componentIDs: f.bundle.components.map(\.rawValue),
            options: GameModeOptions(discordDetection: true))
        try await BlockingIO.run {
            let fs = try ContainedFileSystem(root: paths.root)
            let group = try SafeRelativePath("Runtimes/GameMode/\(bundleID)/starrail")
            try fs.createDirectory(at: SafeRelativePath("\(group)/Games/.incoming-crashed"))
            try store.sweepStaging()
            #expect(try fs.itemType(at: SafeRelativePath("\(group)/Games/.incoming-crashed")) == nil)
            #expect(try fs.itemType(at: SafeRelativePath("\(group)/Games/StarRail.exe")) == .directory)
            try fs.removeItem(at: RuntimeJSONFile.relativePath(bundle.root, root: paths.root))
            try store.sweepStaging()
            #expect(try fs.itemType(at: group) == nil)
        }
    }
}
