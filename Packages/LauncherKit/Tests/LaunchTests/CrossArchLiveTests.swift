// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
import LauncherCore
import RuntimeManager
@testable import Launch

/// Opt-in: `MACGACHA_CROSSARCH_APPS` is the folder holding MetalSharp-Wine.app, `MACGACHA_CROSSARCH_PROBE` a
/// Windows program that runs for a few seconds and `MACGACHA_CROSSARCH_SHIM` an installed Steam shim.
private let live = ProcessInfo.processInfo.environment

@Test(.enabled(if: live["MACGACHA_CROSSARCH_APPS"] != nil), .timeLimit(.minutes(3)))
func crossArchPreparesAPrefixAndItsGameIsSeenUntilItEnds() async throws {
    let bundle = try CrossArch.bundle(in: [URL(fileURLWithPath: #require(live["MACGACHA_CROSSARCH_APPS"]))])
    let probe = URL(fileURLWithPath: try #require(live["MACGACHA_CROSSARCH_PROBE"]))
    let shim = URL(fileURLWithPath: try #require(live["MACGACHA_CROSSARCH_SHIM"]))
    let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent("crossarch-live-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let paths = AppPaths(root: root), runner = SystemProcessRunner(), inspector = SystemProcessInspector()
    let prefix = try await PrefixManager(paths: paths, runner: runner).createPrefix(game: "zzz", bundle: bundle)
    let marker = root.appendingPathComponent("chrome_elf.dll"), misplaced = prefix.appendingPathComponent("drive_c/windows/system32/chrome_elf.dll")
    try Data("marker".utf8).write(to: marker)
    try Data("marker".utf8).write(to: misplaced)
    // Twice: the first launch's copy once broke every later one.
    for _ in 0..<2 {
        _ = try await PrefixManager(paths: paths, runner: runner).createPrefix(game: "zzz", bundle: bundle)
        _ = try await LaunchPreparation(paths: paths, runner: runner).ensure(prefix: prefix, wineBinary: bundle.wineBinary,
            request: PreparationRequest(retina: false, steamShim: shim, dxmtExtras: [], nvidiaKeys: false, windowsVersion: .win11, browserMarker: marker))
    }
    #expect(!FileManager.default.fileExists(atPath: misplaced.path))

    var settings = LaunchSettings.defaults(for: "zzz"); settings.engine = .crossArch
    var environment = try LaunchResolver.resolve(recipe: #require(Recipes.recipe(for: "zzz")), settings: settings, installRoot: probe.deletingLastPathComponent(),
        prefix: prefix, wineBinary: bundle.wineBinary, proxyPort: 1, componentRoots: [.steamShim: shim], baseEnvironment: live).environment
    environment["WINEDEBUG"] = "-all"
    let process = try SystemProcessSpawner().spawn(bundle.wineBinary, arguments: [#"C:\windows\system32\steam.exe"#, WinePath.windowsPath(for: probe), "3000"],
        environment: environment, currentDirectory: probe.deletingLastPathComponent(), output: .discard)
    let name = probe.lastPathComponent.lowercased()
    let scope = ProcessInspectionScope(executableRoots: [bundle.root], identities: [process])
    func games() throws -> [InspectedProcess] {
        try inspector.processes(environmentContains: "WINEPREFIX", value: prefix.path, scope: scope).filter { SessionWatcher.isGame($0, name: name) }
    }
    let deadline = ContinuousClock.now.advanced(by: .seconds(40))
    var seen = false
    while !seen, ContinuousClock.now < deadline { seen = (try? games().isEmpty == false) ?? false; try await Task.sleep(for: .milliseconds(200)) }
    #expect(seen)
    let server = bundle.wineBinary.deletingLastPathComponent().appendingPathComponent("wineserver")
    let ended = try await runner.run(server, arguments: ["-w"], environment: ["WINEPREFIX": prefix.path], currentDirectory: nil)
    #expect(ended.exitCode == 0)
    #expect(try games().isEmpty)
    let reaper = OwnedWrapperReaper(identity: process)
    #expect(try await reaper.poll())
    try FileManager.default.removeItem(at: root)
}

/// A copy whose server was replaced isn't trusted, though the app's own program is intact.
@Test(.enabled(if: live["MACGACHA_CROSSARCH_APPS"] != nil))
func aReplacedServerIsRefused() throws {
    let app = URL(fileURLWithPath: try #require(live["MACGACHA_CROSSARCH_APPS"])).appendingPathComponent(CrossArch.appName)
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("crossarch-signed-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let copy = root.appendingPathComponent(CrossArch.appName), code = "Contents/MacOS"
    try FileManager.default.createDirectory(at: copy.appendingPathComponent(code), withIntermediateDirectories: true)
    for path in ["Contents/Info.plist", "Contents/_CodeSignature", "\(code)/wine", "\(code)/wineserver"] {
        try FileManager.default.copyItem(at: app.appendingPathComponent(path), to: copy.appendingPathComponent(path))
    }
    #expect(CrossArch.isSigned(copy))
    try FileManager.default.removeItem(at: copy.appendingPathComponent("\(code)/wineserver"))
    try FileManager.default.copyItem(at: URL(fileURLWithPath: "/usr/bin/true"), to: copy.appendingPathComponent("\(code)/wineserver"))
    #expect(!CrossArch.isSigned(copy))
}
