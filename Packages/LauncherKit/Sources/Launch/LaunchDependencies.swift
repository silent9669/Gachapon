// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore
import RuntimeManager

public struct LaunchRuntimeSelection: Sendable {
    public let bundle: InstalledRuntimeBundle
    /// Compiled recipe identity; installation, journal and pins retain the actual bundle ID.
    public let runtimeProfileID: String
    public let componentIDs: [String]
    public let componentRoots: [ComponentKind: URL]
    public let compatibilityComponentIDs: [ComponentKind: String]
    public init(bundle: InstalledRuntimeBundle, componentIDs: [String], componentRoots: [ComponentKind: URL],
        compatibilityComponentIDs: [ComponentKind: String] = [:], runtimeProfileID: String? = nil) {
        self.bundle = bundle; self.runtimeProfileID = runtimeProfileID ?? bundle.id.rawValue
        self.componentIDs = componentIDs; self.componentRoots = componentRoots
        self.compatibilityComponentIDs = compatibilityComponentIDs
    }
}

public protocol LaunchRuntimeProviding: Sendable {
    func selection(for settings: LaunchSettings) async throws -> LaunchRuntimeSelection
    /// The runtime for one game: the player's MetalSharp Wine when its engine needs it.
    func selection(for settings: LaunchSettings, game: String) async throws -> LaunchRuntimeSelection
}
public extension LaunchRuntimeProviding {
    func selection(for settings: LaunchSettings, game: String) async throws -> LaunchRuntimeSelection { try await selection(for: settings) }
}
public protocol LaunchPrefixProviding: Sendable {
    func prefixURL(game: String, bundle: InstalledRuntimeBundle) async throws -> URL
    func createPrefix(game: String, bundle: InstalledRuntimeBundle) async throws -> URL
}
public protocol LaunchPreparing: Sendable {
    @discardableResult func ensure(prefix: URL, wineBinary: URL, request: PreparationRequest) async throws -> PreparationOutcome
}

extension PrefixManager: LaunchPrefixProviding {
    public func prefixURL(game: String, bundle: InstalledRuntimeBundle) async throws -> URL {
        try prefixURL(game: game, bundle: bundle.id)
    }
}
extension LaunchPreparation: LaunchPreparing {}

/// Selection validates existing installations; Play never downloads a runtime implicitly.
public struct LiveLaunchRuntimes: LaunchRuntimeProviding {
    private let manifest: RuntimeManifest?
    private let paths: AppPaths?
    private let snapshot: (@Sendable () async throws -> RuntimeCatalogSnapshot)?
    private let manager: RuntimeBundleManager
    private let store: RuntimeStore
    private let crossArch: @Sendable () throws -> InstalledRuntimeBundle = { try CrossArch.bundle() }
    public init(manifest: RuntimeManifest, manager: RuntimeBundleManager, store: RuntimeStore) {
        self.manifest = manifest; self.paths = nil; self.snapshot = nil; self.manager = manager; self.store = store
    }
    public init(paths: AppPaths, manager: RuntimeBundleManager, store: RuntimeStore, snapshot: @escaping @Sendable () async throws -> RuntimeCatalogSnapshot) {
        self.manifest = nil; self.paths = paths; self.snapshot = snapshot; self.manager = manager; self.store = store
    }
    /// The helpers and their pins stay those of the selected D3DMetal bundle; only Wine changes.
    public func selection(for settings: LaunchSettings, game: String) async throws -> LaunchRuntimeSelection {
        let selected = try await selection(for: settings)
        guard settings.engine(for: game) != .rosetta else { return selected }
        let crossArch = crossArch
        let bundle = try await BlockingIO.run { try crossArch() }
        return LaunchRuntimeSelection(bundle: bundle, componentIDs: selected.componentIDs, componentRoots: selected.componentRoots,
            compatibilityComponentIDs: selected.compatibilityComponentIDs)
    }
    public func selection(for settings: LaunchSettings) async throws -> LaunchRuntimeSelection {
        let current = try await snapshot?()
        guard let manifest = current?.manifest ?? manifest else { throw LauncherError.io("Runtime catalog unavailable") }
        let selectedManager: RuntimeBundleManager
        if let paths {
            let consent = ConsentStore(url: paths.consent, root: paths.root)
            selectedManager = RuntimeBundleManager(manifest: manifest, store: store, consent: consent, installer: ComponentInstaller(store: store, consent: consent))
        } else { selectedManager = manager }
        guard let definition = manifest.defaultBundle(for: settings.backend),
            let bundle = try await selectedManager.installed(definition) else { throw LauncherError.io("Install the selected runtime bundle first") }
        let (roots, ids) = try await BlockingIO.run {
            let records = try store.installed()
            var roots: [ComponentKind: URL] = [:], ids: [ComponentKind: String] = [:]
            for component in manifest.components where [.jadeite, .steamShim, .crypt32Fix, .surroundAudio, .genshinFps].contains(component.kind) {
                if let current {
                    guard current.helper(kind: component.kind, for: definition.id)?.id == component.id else { continue }
                } else if ![ComponentKind.jadeite, .steamShim].contains(component.kind) &&
                    ![Crypt32Fix.componentID, SurroundAudio.componentID, GenshinFps.componentID].contains(component.id.rawValue) { continue }
                if records.contains(where: { $0.kind == component.kind && $0.version == component.version.rawValue }) {
                    roots[component.kind] = store.installURL(for: component); ids[component.kind] = component.id.rawValue
                }
            }
            return (roots, ids)
        }
        return LaunchRuntimeSelection(bundle: bundle, componentIDs: definition.components.map(\.rawValue),
            componentRoots: roots, compatibilityComponentIDs: ids, runtimeProfileID: current?.profile(for: definition.id)?.rawValue)
    }
}

package protocol LaunchSessionProxy: Sendable {
    var port: UInt16 { get }
    func stop() async
}
extension SessionProxy: LaunchSessionProxy {}

package struct ClockSessionLogTicker: SessionLogTicker {
    let clock: any Clock<Duration>
    package func start(_ action: @escaping @Sendable () -> Void) -> LogTickCancellation {
        let clock = clock
        let worker = Task {
            do {
                while !Task.isCancelled {
                    try await clock.sleep(for: .seconds(5))
                    try Task.checkCancellation()
                    try await BlockingIO.run { action() }
                }
            } catch { }
        }
        return LogTickCancellation { worker.cancel() }
    }
}
