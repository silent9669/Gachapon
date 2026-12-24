// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import RuntimeManager

@MainActor extension AppModel {
    /// One downloadable part of a dependency, with the license it ships under.
    struct RuntimePart: Identifiable, Equatable {
        let id: String
        let name: String
        let license: String
        let licenseURL: URL?
    }

    /// A recommended version counts as an update only when the current selections can take it.
    /// A pinned version stays: it can be newer than the recommended one, so an "update" would be a downgrade.
    func runtimeOffersUpdate(_ id: String) -> Bool {
        let family = rows.first { $0.id == id }?.familyID
        let keepsPinned = rows.contains { $0.familyID == family && $0.id != id && runtimeIsPinned($0.id) }
        return runtimeIsRecommended(id) && !keepsPinned && (runtimeCatalog == nil || (try? runtimeVersionTarget(id)) != nil)
    }

    /// The newer version of every family that has one, in Dependencies order.
    var availableRuntimeUpdates: [String] {
        guard runtimeCatalog != nil else { return [] }
        return RuntimeVersionGroup.group(rows).compactMap { group in
            if case .updateAvailable(_, let newer) = group.status(selected: runtimeIsSelected, recommended: runtimeOffersUpdate, hasCatalog: true) {
                newer.id
            } else { nil }
        }
    }

    func updateAllRuntimes() {
        pendingRuntimeUpdates = availableRuntimeUpdates
        advanceRuntimeUpdates()
    }

    /// Starts the next queued update once nothing else changes the catalog. A bundle update can
    /// already move a helper, so each queued version is checked again before it starts.
    func advanceRuntimeUpdates() {
        while runtimeCatalogMutationID == nil, !pendingRuntimeUpdates.isEmpty {
            let next = pendingRuntimeUpdates.removeFirst()
            if availableRuntimeUpdates.contains(next) && canUseRuntimeVersion(next) { useRuntimeVersion(next) }
        }
        if runtimeCatalogMutationID == nil, pendingRuntimeUpdates.isEmpty, let game = setupAfterRuntimeUpdates {
            setupAfterRuntimeUpdates = nil
            installRecommended(for: game)
        }
        if runtimeCatalogMutationID == nil, pendingRuntimeUpdates.isEmpty, let games = setUpAfterRuntimeUpdates {
            setUpAfterRuntimeUpdates = nil
            setUpRuntimes(for: games)
        }
    }

    /// What a dependency row installs: the bundle's components, or the component itself.
    func runtimeParts(_ id: String) -> [RuntimePart] {
        guard let manifest = runtimeCatalog?.catalog.manifest ?? manifest else { return [] }
        let ids = manifest.bundles.first { $0.id.rawValue == id }.map { Set($0.components.map(\.rawValue)) } ?? [id]
        return manifest.components.filter { ids.contains($0.id.rawValue) }.map { component in
            RuntimePart(id: component.id.rawValue, name: "\(Self.kindName(component.kind)) \(component.version.rawValue)",
                license: component.consent != nil ? String(localized: "Apple license") : component.license.name, licenseURL: component.license.url)
        }
    }
}
