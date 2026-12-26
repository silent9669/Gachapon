// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
import LauncherCore
import TestSupport
@testable import RuntimeManager

@Suite struct CrossArchMarkerTests {
    /// The copy 1.8.0 left beside reg.exe made MetalSharp Wine refuse every command from the second launch on.
    @Test func theMisplacedMarkerIsGoneBeforeAnyWineCommandAndTheNewOneSitsBesideNoProgram() async throws {
        try await BlockingIO.run {
            let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent("crossarch-\(UUID().uuidString)", isDirectory: true)
            defer { try? FileManager.default.removeItem(at: root) }
            let wine = root.appendingPathComponent("wine-app/MacOS/wine"), marker = root.appendingPathComponent("game/chrome_elf.dll")
            for file in [wine, marker] {
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data("marker".utf8).write(to: file)
            }
            let paths = AppPaths(root: root.appendingPathComponent("support", isDirectory: true))
            try FileManager.default.createDirectory(at: paths.root, withIntermediateDirectories: true)
            let bundle = try InstalledRuntimeBundle(id: SafeIdentifier("crossarch-metalsharp17.0"), root: wine.deletingLastPathComponent().deletingLastPathComponent(),
                wineBinary: wine, digest: Digest(algorithm: .sha256, hex: String(repeating: "a", count: 64)), source: .download)
            let windows = paths.prefixes.appendingPathComponent("zzz-crossarch-metalsharp17.0/drive_c/windows", isDirectory: true)
            let misplaced = windows.appendingPathComponent("system32/chrome_elf.dll")
            let runner = FakeProcessRunner { _ in
                ProcessResult(exitCode: FileManager.default.fileExists(atPath: misplaced.path) ? 1 : 0, stdout: Data(), stderr: Data())
            }
            let manager = PrefixManager(paths: paths, runner: runner, inspector: IdlePrefixInspector())
            _ = try await manager.createPrefix(game: "zzz", bundle: bundle)
            for folder in ["system32", "system"] {
                try FileManager.default.createDirectory(at: windows.appendingPathComponent(folder), withIntermediateDirectories: true)
            }
            try Data("marker".utf8).write(to: misplaced)
            for _ in 0..<2 {
                let prefix = try await manager.createPrefix(game: "zzz", bundle: bundle)
                _ = try await LaunchPreparation(paths: paths, runner: runner, inspector: IdlePrefixInspector()).ensure(prefix: prefix, wineBinary: wine,
                    request: PreparationRequest(retina: false, steamShim: nil, dxmtExtras: [], nvidiaKeys: false, windowsVersion: .win11, browserMarker: marker))
                #expect(runner.invocations.contains { $0.arguments.contains("UseNotchArea") })
                #expect(!FileManager.default.fileExists(atPath: misplaced.path))
                #expect(try Data(contentsOf: windows.appendingPathComponent("system/chrome_elf.dll")) == Data("marker".utf8))
            }
        }
    }
}
