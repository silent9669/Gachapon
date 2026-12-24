// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
@testable import RuntimeManager

/// Gachapon 1.0 stored revision 1 against a three-profile baseline. After the app bundles
/// upstream's seven profiles, restoring adds app-owned bindings for the new ones; the first
/// published revision that binds them differently must still be accepted.
@Test func storedRevisionOneAcceptsThePublishedRevisionAfterBaselineExpansion() async throws {
    var root = URL(fileURLWithPath: #filePath)
    for _ in 0..<5 { root.deleteLastPathComponent() }
    let fixtures = root.appendingPathComponent("Packages/LauncherKit/Tests/RuntimeManagerTests/Fixtures")
    let baseline = try RuntimeManifest.load(from: root.appendingPathComponent("App/Resources/runtime-manifest.json"))
    let old = try JSONDecoder().decode(RuntimeCatalog.self, from: Data(contentsOf: fixtures.appendingPathComponent("gachapon-catalog-r1.json")))
    let store = RuntimeCatalogStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("catalog-upgrade-\(UUID().uuidString)"))
    let first = RuntimeCatalogService(baseline: try RuntimeManifest(components: old.manifest.components, bundles: old.manifest.bundles), store: store)
    #expect(try await first.accept(metadata: JSONEncoder().encode(old)).catalog.revision == 1)
    let upgraded = RuntimeCatalogService(baseline: baseline, store: store)
    #expect(try await upgraded.snapshot().catalog.revision == 1)
    let current = try Data(contentsOf: root.appendingPathComponent("RuntimeCatalog/runtime-catalog.json"))
    #expect(try await upgraded.accept(metadata: current).catalog.revision == 10)
}
