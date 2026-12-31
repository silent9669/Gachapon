// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import DownloadEngine
import GameLibrary
import Launch
import LauncherCore
import RuntimeManager
import SwiftUI

/// Every runtime Gachapon manages, one card per category, and the disk space installed versions hold.
struct DependenciesView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if model.isStarting && model.rows.isEmpty {
                ProgressView("Checking installed dependencies…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // The graphics layers with their versions, then one card per helper category.
                ScrollView {
                    VStack(spacing: 16) {
                        DependencyUpdatesBar()
                        let layers = groups(in: .runtimes)
                        HStack(alignment: .top, spacing: 16) {
                            ForEach(layers.filter { $0.id.hasPrefix("bundle-") }) { GraphicsVersionsCard(group: $0) }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        HStack(alignment: .top, spacing: 16) {
                            VStack(spacing: 16) {
                                card(.runtimes, layers.filter { !$0.id.hasPrefix("bundle-") })
                                card(.compatibility, groups(in: .compatibility))
                                ShaderCacheSection()
                            }
                            VStack(spacing: 16) {
                                card(.extras, groups(in: .extras))
                                StorageSection()
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                }
                .scrollBounceBehavior(.basedOnSize)
                .themedSurface()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .pageBackground()
        .navigationTitle("Dependencies")
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        // Opening the page looks for new versions by itself, at most once an hour.
        .task(id: model.isStarting) { if !model.isStarting { model.scheduleRuntimeCatalogRefresh() } }
    }

    @ViewBuilder private func card(_ category: RuntimeCategory, _ groups: [RuntimeVersionGroup]) -> some View {
        if !groups.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text(category.title).font(.headline).padding(.bottom, 6)
                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    if index > 0 { Divider().padding(.leading, 40) }
                    DependencyGroupRow(group: group).padding(.vertical, 10)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
        }
    }

    private func groups(in category: RuntimeCategory) -> [RuntimeVersionGroup] {
        RuntimeVersionGroup.group(model.rows).filter { $0.category == category }
    }
}

// MARK: - Updates

/// Whether every dependency is current, when that was last checked, and the two actions for it.
private struct DependencyUpdatesBar: View {
    @Environment(AppModel.self) private var model

    private var updates: [RuntimeRow] {
        model.availableRuntimeUpdates.compactMap { id in model.rows.first { $0.id == id } }
    }
    /// Pinned versions that differ from the recommended one, so no update is offered for them.
    private var pinned: [RuntimeRow] {
        RuntimeVersionGroup.group(model.rows).compactMap { group in
            guard group.rows.contains(where: { model.runtimeIsRecommended($0.id) }) else { return nil }
            return group.rows.first { model.runtimeIsPinned($0.id) && !model.runtimeIsRecommended($0.id) }
        }
    }
    /// With Wine: an update can keep the graphics version and change only the Wine under it.
    private func name(_ row: RuntimeRow) -> String { "\(row.kindName) \(DependencyText.name(row))" }
    private var isInstalling: Bool {
        !model.pendingRuntimeUpdates.isEmpty || model.rows.contains { if case .working = $0.state { true } else { false } }
    }

    var body: some View {
        let updates = updates
        HStack(spacing: 12) {
            Group {
                if isInstalling || model.runtimeCatalogRefreshing {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: symbol(updates)).font(.title2).foregroundStyle(tint(updates))
                }
            }
            .frame(width: 28)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                title(updates).font(.headline).lineLimit(1)
                if !updates.isEmpty {
                    Text(verbatim: updates.map(name).formatted(.list(type: .and)))
                        .detailStyle().lineLimit(1)
                } else if !pinned.isEmpty {
                    // Explains why a newer or recommended version below isn't offered as an update.
                    Text("Pinned: \(pinned.map(name).formatted(.list(type: .and)))").detailStyle().lineLimit(1)
                }
                lastChecked
            }
            Spacer(minLength: 12)
            Button("Check for Updates", systemImage: "arrow.clockwise") { Task { await model.refreshRuntimes() } }
                .buttonStyle(.mgSecondary)
                .uiSound(.refresh)
                .disabled(model.isStarting || model.runtimeCatalogRefreshing)
                .help("Check installed dependencies and look for updates")
            if !updates.isEmpty {
                Button("Update All", systemImage: "arrow.down.circle") { model.updateAllRuntimes() }
                    .buttonStyle(.mgSecondary)
                    .disabled(!model.pendingRuntimeUpdates.isEmpty || !model.canChangeRuntimeCatalog)
                    .help("Install every dependency update")
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
    }

    private func title(_ updates: [RuntimeRow]) -> Text {
        if isInstalling { return Text("Installing…") }
        if model.runtimeCatalogRefreshing { return Text("Checking for updates…") }
        if updates.count > 1 { return Text("\(updates.count) updates available") }
        if updates.count == 1 { return Text("Update available") }
        if model.runtimeCatalogCheckFailed { return Text("Couldn't check for new versions") }
        // Without a check there's nothing to promise yet.
        return model.runtimeCatalogCheckedAt == nil ? Text("Dependencies") : Text("No updates available")
    }

    private func symbol(_ updates: [RuntimeRow]) -> String {
        if !updates.isEmpty { return "arrow.down.circle.fill" }
        if model.runtimeCatalogCheckFailed { return "exclamationmark.triangle.fill" }
        return model.runtimeCatalogCheckedAt == nil ? "shippingbox" : "checkmark.circle.fill"
    }

    private func tint(_ updates: [RuntimeRow]) -> AnyShapeStyle {
        if !updates.isEmpty { return AnyShapeStyle(.tint) }
        if model.runtimeCatalogCheckFailed { return AnyShapeStyle(.orange) }
        return model.runtimeCatalogCheckedAt == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.green)
    }

    @ViewBuilder private var lastChecked: some View {
        if let date = model.runtimeCatalogCheckedAt {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                Group {
                    if context.date.timeIntervalSince(date) < 60 {
                        Text("Last checked just now")
                    } else {
                        Text("Last checked \(date.formatted(.relative(presentation: .named)))")
                    }
                }
                .detailStyle().monospacedDigit()
            }
        }
    }
}

// MARK: - Runtime families

/// One runtime family as a list row: icon, active version, state, users, action and a quiet menu;
/// the version list folds away behind a disclosure.
private struct DependencyGroupRow: View {
    @Environment(AppModel.self) private var model
    let group: RuntimeVersionGroup
    @State private var removing: RuntimeRow?
    @State private var expanded = false
    @State private var size: Int64?
    @State private var showsDetails = false

    private var hasCatalog: Bool { model.runtimeCatalog != nil }
    private var status: RuntimeVersionGroup.Status {
        // Offer only updates the current setup can take: the Wine 11.22 surround helper waits for
        // the Wine 11.22 bundle instead of showing an Update button that can't be pressed.
        group.status(selected: model.runtimeIsSelected, recommended: model.runtimeOffersUpdate, hasCatalog: hasCatalog)
    }
    private var active: RuntimeRow? { group.active(selected: model.runtimeIsSelected, hasCatalog: hasCatalog) }
    private var showsVersions: Bool { group.rows.count > 1 }

    /// Where the version in use is installed: a bundle's own folder, or Runtimes/<kind>/<version>.
    private var folder: URL? {
        guard let active else { return nil }
        if let bundle = model.installedBundles[active.id] { return bundle.root }
        guard case .installed = active.state, let kind = active.componentKind else { return nil }
        return model.paths.runtimes.appendingPathComponent(kind.rawValue).appendingPathComponent(active.version)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            main
            if showsVersions {
                DisclosureGroup(isExpanded: $expanded) {
                    VStack(spacing: 0) {
                        ForEach(Array(group.rows.enumerated()), id: \.element.id) { index, row in
                            if index > 0 { Divider() }
                            VersionRow(row: row, isActive: row.id == active?.id, remove: { removing = row })
                        }
                    }
                } label: {
                    Text("Versions").font(.callout).foregroundStyle(.secondary)
                }
                // Indented to the title column, past the 28 pt icon and its gap.
                .padding(.leading, 40)
                .padding(.vertical, 4)
            }
        }
        .task(id: folder) {
            size = nil
            if let folder { size = await FolderSize.measure(folder) }
        }
        .confirmationDialog(removalTitle, isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })) {
            Button("Remove", role: .destructive) {
                if let removing { Task { await model.remove(removing.id) } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Games that use this version won't start until you install it again.")
        }
        .sheet(isPresented: $showsDetails) {
            DependencyDetails(group: group, active: activeRowForMenu, size: size)
        }
    }

    private var removalTitle: String {
        guard let removing else { return "" }
        return String(localized: "Remove \(removing.kindName) \(DependencyText.display(removing.version))?")
    }

    private var main: some View {
        HStack(alignment: .center, spacing: 12) {
            DependencyIcon(familyID: group.id)
            VStack(alignment: .leading, spacing: 3) {
                // The name gets the whole line; the status shares the purpose line below it.
                Text(group.rows[0].kindName).font(.callout.weight(.semibold)).lineLimit(1)
                // In a narrow window the purpose steps aside rather than ending after two letters.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        badge.lineLimit(1).fixedSize()
                        if let purpose = DependencyIcon.purpose(group.id) {
                            Text(purpose).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    badge.lineLimit(1).fixedSize()
                }
                detail
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 10)
            // Only what a row has takes room, so a narrow window doesn't cut off its name.
            UsedByIcons(familyID: group.id).fixedSize()
            actions.fixedSize()
            ActiveMenu(row: activeRowForMenu, remove: { removing = activeRowForMenu }, reveal: folder, details: { showsDetails = true })
                .frame(width: 24)
        }
    }

    /// The menu acts on the version in use, or the only row when there is none.
    private var activeRowForMenu: RuntimeRow { active ?? group.rows[0] }

    @ViewBuilder private var badge: some View {
        switch status {
        case .ready: StatusBadge(title: String(localized: "Installed"), tint: .green)
        case .updateAvailable: StatusBadge(title: String(localized: "Update available"), tint: .accentColor)
        case .notInstalled: StatusBadge(title: String(localized: "Not installed"), tint: .secondary)
        case .failed: StatusBadge(title: String(localized: "Failed"), tint: .orange)
        case .damaged: StatusBadge(title: String(localized: "Damaged"), tint: .red)
        case .working: EmptyView()
        }
    }

    @ViewBuilder private var detail: some View {
        switch status {
        case .working(let row):
            InstallProgress(row: row, showsVersion: showsVersions)
        case .failed(_, let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .labelStyle(TintedIconLabelStyle(tint: .orange))
                .lineLimit(2)
                .textSelection(.enabled)
                .detailStyle()
        case .notInstalled(let row):
            // The license moves to the tooltip: the size must never be squeezed.
            Text(downloadText(row)).detailStyle()
                .help(Text(verbatim: DependencyText.license(row)))
        case .ready(let row), .updateAvailable(let row, _):
            ActiveVersionLine(row: row, size: size)
        case .damaged:
            Text("A copy on disk is damaged. Remove it, then set it up again.").detailStyle()
        }
    }

    /// One right-aligned cell: the rare GPTK import joins Set Up without moving
    /// the cell's right edge, so every button ends at the same x.
    /// "About 48 kB to download" — without the license, which sits in the tooltip.
    private func downloadText(_ row: RuntimeRow) -> String {
        guard let size = row.downloadSize, size > 0 else { return DependencyText.license(row) }
        return String(localized: "About \(ByteSize.text(size)) to download")
    }

    @ViewBuilder private var actions: some View {
        HStack(spacing: 8) {
            switch status {
            case .working(let row):
                if case .working(let phase, _) = row.state, phase != .deleting && phase != .cleaningUp {
                    Button("Cancel") { model.cancel(row.id) }
                        .buttonStyle(.mgSecondary).controlSize(.small)
                }
            case .notInstalled(let row), .failed(let row, _):
                if row.canImportGPTK {
                    Button("Import…") { model.importGPTK(row.id) }
                        .buttonStyle(.mgSecondary).controlSize(.small)
                }
                SetUpButton(row: row)
            case .updateAvailable(_, let newer):
                Button("Update", systemImage: "arrow.down.circle") { model.useRuntimeVersion(newer.id) }
                    .buttonStyle(.mgSecondary).controlSize(.small)
                    .frame(minWidth: 84)
                    .disabled(model.runtimeCatalog != nil && !model.canUseRuntimeVersion(newer.id))
                    .help(String(localized: "Use \(DependencyText.name(newer)) for every game"))
            case .ready, .damaged:
                EmptyView()
            }
        }
        .controlSize(.small)
    }
}

/// The games this dependency serves, side by side so removing it has no surprises.
struct UsedByIcons: View {
    @Environment(AppModel.self) private var model
    let familyID: String
    /// Overlap more than three icons, so they fit a list row's fixed column.
    var stacks = true

    private var overlaps: Bool { stacks && games.count > 3 }
    private var games: [LauncherGame] { DependencyUsers.games(familyID, model: model) }

    var body: some View {
        if !games.isEmpty {
            HStack(spacing: overlaps ? -4 : 4) {
                ForEach(games) { game in
                    Group {
                        if let icon = model.gameArt[game.id]?.icon {
                            LocalImage(url: icon)
                        } else {
                            RoundedRectangle(cornerRadius: 5, style: .continuous).fill(game.tint.opacity(0.25))
                        }
                    }
                    .frame(width: 18, height: 18)
                    .clipShape(.rect(cornerRadius: 5, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(.background, lineWidth: overlaps ? 1 : 0) }
                    .help(game.name)
                }
            }
        }
    }
}

/// The games a dependency family serves.
@MainActor enum DependencyUsers {
    static func games(_ familyID: String, model: AppModel) -> [LauncherGame] {
        model.visibleGames.filter { game in
            guard let family = GameDefinition.find(game.id)?.family else { return false }
            switch familyID {
            case "bundle-dxmt": return model.launchSettings(for: game.id).backend == .dxmt
            case "bundle-d3dmetal": return model.launchSettings(for: game.id).backend == .d3dmetal
            case "component-jadeite": return family == .starrail || family == .honkaiImpact
            case "component-genshinFps": return family == .genshin
            case "component-surroundAudio": return family == .genshin
            case "component-steamShim", "component-crypt32Fix": return family != .starrail && family != .honkaiImpact
            default: return false
            }
        }
    }
}

/// Everything about one dependency in one place: the version in use, its size, the games
/// using it and what it contains, each part with a link to its license.
struct DependencyDetails: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let group: RuntimeVersionGroup
    let active: RuntimeRow
    let size: Int64?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                DependencyIcon(familyID: group.id)
                VStack(alignment: .leading, spacing: 2) {
                    Text(active.kindName).font(.title3.weight(.semibold))
                    if let purpose = DependencyIcon.purpose(group.id) { Text(purpose).foregroundStyle(.secondary) }
                }
            }
            Form {
                LabeledContent("Version", value: DependencyText.name(active))
                if let size { LabeledContent("Size", value: ByteSize.text(size)) }
                let games = DependencyUsers.games(group.id, model: model)
                if !games.isEmpty {
                    Section("Used by") {
                        ForEach(games) { game in
                            LabeledContent(game.name) {
                                if let backend = active.backend, let ran = model.performance(for: game.id, backend: backend, directX12: model.usesDirectX12(game.id)) {
                                    Text("\(Int(ran.fps.rounded())) FPS").monospacedDigit()
                                }
                            }
                        }
                    }
                }
                let parts = model.runtimeParts(active.id)
                if !parts.isEmpty {
                    Section("Included") {
                        ForEach(parts) { part in
                            LabeledContent(DependencyText.display(part.name)) {
                                if let url = part.licenseURL { Link(part.license, destination: url) } else { Text(part.license) }
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            HStack {
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(.mgPrimary).keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Storage

/// What installed runtimes hold on disk, and old versions Clean Up can free.
private struct StorageSection: View {
    @Environment(AppModel.self) private var model
    @State private var sizes: [String: Int64] = [:]
    @State private var cleaning = false

    /// Only bundle folders are published; components have no manager-exposed path yet.
    /// `name` is the family's display name, `title` adds its version for dialogs.
    private var installed: [(id: String, name: String, title: String, size: Int64)] {
        model.installedBundles.values.map { bundle in
            let row = model.rows.first { $0.id == bundle.id.rawValue }
            let name = row?.kindName ?? bundle.id.rawValue
            let title = row.map { "\(name) \(DependencyText.name($0))" } ?? name
            return (id: bundle.id.rawValue, name: name, title: title, size: sizes[bundle.id.rawValue] ?? 0)
        }
        .sorted { $0.title < $1.title }
    }

    private var operationRunning: Bool {
        model.isRuntimeOperationRunning || model.isGameOperationRunning || !model.runtimeSetupProgress.isEmpty
    }

    /// The active or pinned versions, plus whatever a live game currently needs.
    private var keepIDs: Set<String> {
        var keep = Set<String>()
        for group in RuntimeVersionGroup.group(model.rows) {
            if let row = group.active(selected: model.runtimeIsSelected, hasCatalog: model.runtimeCatalog != nil) {
                keep.insert(row.id)
            }
            keep.formUnion(group.rows.filter { model.runtimeIsPinned($0.id) }.map(\.id))
        }
        for game in model.visibleGames where model.launchState(for: game.id) != nil {
            if let bundle = model.runtimeProfile(for: model.launchSettings(for: game.id).backend) { keep.insert(bundle) }
        }
        return keep
    }

    private var items: [RuntimeCleanup.Item] {
        RuntimeCleanup.removable(installed: installed.map { (id: $0.id, title: $0.title, size: $0.size) },
            keepIDs: keepIDs, operationRunning: operationRunning)
    }

    /// The total and Clean Up over the share bar, then one legend row per graphics layer.
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Storage", systemImage: "internaldrive").font(.headline)
                Spacer()
                Text(totalBytes > 0 ? ByteSize.text(totalBytes) : "—").font(.headline).monospacedDigit()
                Button("Clean Up…") { cleaning = true }
                    .buttonStyle(.mgSecondary)
                    .disabled(items.isEmpty)
            }
            if totalBytes > 0 {
                ShareBar(segments: segments)
                HStack(spacing: 16) {
                    ForEach(segments) { segment in
                        Label {
                            Text(verbatim: segment.id + " " + ByteSize.text(Int64(segment.value)))
                        } icon: {
                            Circle().fill(segment.tint).frame(width: 7, height: 7)
                        }
                        .detailStyle()
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
        .task(id: measureKey) { await measure() }
        .confirmationDialog("Clean Up Old Versions?", isPresented: $cleaning) {
            ForEach(items) { item in
                Button(role: .destructive) { Task { await model.remove(item.id) } } label: {
                    Text("\(item.title) · \(ByteSize.text(item.size))", comment: "Joins two parts of a status line")
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Free \(ByteSize.text(RuntimeCleanup.totalSize(items))). The version each game uses stays.", comment: "The argument is the total freeable size")
        }
    }

    private var totalBytes: Int64 { installed.reduce(Int64(0)) { $0 + $1.size } }

    /// One segment per graphics layer, its versions added up.
    private var segments: [ShareBar.Segment] {
        Dictionary(grouping: installed.filter { $0.size > 0 }, by: \.name).mapValues { Double($0.reduce(0) { $0 + $1.size }) }
            .sorted { $0.value > $1.value }
            .enumerated().map { index, layer in
                // The largest is strongest; the rest step down in the same gray.
                ShareBar.Segment(id: layer.key, tint: Color(nsColor: .textColor).opacity(max(0.2, 0.85 - 0.5 * Double(index))), value: layer.value)
            }
    }

    private var measureKey: String {
        model.installedBundles.keys.sorted().joined(separator: "|")
    }

    private func measure() async {
        var next: [String: Int64] = [:]
        for (id, bundle) in model.installedBundles {
            next[id] = await FolderSize.measure(bundle.root)
        }
        sizes = next
    }
}

/// The version games use, with its pin. Pinned versions stay put when a newer one appears.
private struct ActiveVersionLine: View {
    @Environment(AppModel.self) private var model
    let row: RuntimeRow
    let size: Int64?

    var body: some View {
        let pinned = model.runtimeIsPinned(row.id)
        Label {
            let using = String(localized: "Using \(DependencyText.name(row))")
            Text(verbatim: size.map { StatusText.joined(using, ByteSize.text($0)) } ?? using).monospacedDigit()
        } icon: {
            Image(systemName: pinned ? "pin.fill" : "checkmark.circle.fill")
        }
        .labelStyle(TintedIconLabelStyle(tint: pinned ? .orange : .green))
        .help(pinned
            ? Text(verbatim: String(localized: "Pinned. Gachapon keeps this version even when a newer one is recommended.") + " " + DependencyText.source(row))
            : Text(verbatim: DependencyText.source(row)))
        .detailStyle()
    }
}

/// Secondary actions for the version in use: pinning, removal and the folder stay out of the way.
private struct ActiveMenu: View {
    @Environment(AppModel.self) private var model
    let row: RuntimeRow
    let remove: () -> Void
    let reveal: URL?
    let details: () -> Void

    var body: some View {
        Menu {
            Button("Details…", systemImage: "info.circle", action: details)
            Divider()
            if model.runtimeCatalog != nil && model.runtimeIsSelected(row.id) {
                if !model.runtimeIsPinned(row.id) {
                    Button("Keep This Version", systemImage: "pin") { model.useRuntimeVersion(row.id, pinned: true) }
                        .disabled(!model.canUseRuntimeVersion(row.id))
                } else if model.runtimeIsRecommended(row.id) {
                    Button("Unpin", systemImage: "pin.slash") { model.useRuntimeVersion(row.id) }
                        .disabled(!model.canUseRuntimeVersion(row.id))
                }
                Divider()
            }
            if let reveal {
                Button("Show in Finder", systemImage: "folder") {
                    NSWorkspace.shared.activateFileViewerSelecting([reveal])
                }
            }
            Button("Remove…", systemImage: "trash", role: .destructive, action: remove)
                .disabled(!model.canRemoveRuntime(row.id))
        } label: {
            Image(systemName: "ellipsis").frame(width: 26, height: 26).glassEffect(.regular.interactive(), in: .circle).contentShape(.circle)
        }
        .glassMenu()
        .help("More actions")
    }
}

/// One row per known version, in catalog order. The version in use carries a check mark.
private struct VersionRow: View {
    @Environment(AppModel.self) private var model
    let row: RuntimeRow
    let isActive: Bool
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isActive ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isActive ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                .frame(width: 16)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(DependencyText.name(row))
                    .font(.callout)
                    .monospacedDigit()
                if case .working = row.state {
                    InstallProgress(row: row, showsVersion: false)
                } else {
                    Text(caption).detailStyle()
                }
            }
            Spacer(minLength: 8)
            if !isActive { trailing }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private var caption: String {
        var parts: [String] = []
        if isActive {
            // A selected version that isn't on disk yet is what Set Up installs, not what games use.
            let installed = if case .installed = row.state { true } else { false }
            let state = installed ? String(localized: "In use") : String(localized: "Selected")
            parts.append(model.runtimeIsPinned(row.id) ? StatusText.joined(state, String(localized: "Pinned")) : state)
        }
        if model.runtimeIsRecommended(row.id) { parts.append(String(localized: "Recommended")) }
        switch row.state {
        case .installed: parts.append(DependencyText.source(row))
        case .notInstalled: parts.append(DependencyText.download(row))
        case .failed(let message): parts.append(message)
        case .invalid(let reason, _): parts.append(String(localized: "Damaged: \(reason)"))
        case .working: break
        }
        return parts.reduce("") { $0.isEmpty ? $1 : StatusText.joined($0, $1) }
    }

    @ViewBuilder private var trailing: some View {
        switch row.state {
        case .installed:
            if model.runtimeCatalog != nil {
                Button("Use") { model.useRuntimeVersion(row.id) }
                    .buttonStyle(.mgSecondary)
                    .controlSize(.small)
                    .disabled(!model.canUseRuntimeVersion(row.id))
                    .help(String(localized: "Use \(DependencyText.name(row)) for every game"))
            }
            Button("Remove…", systemImage: "trash", action: remove)
                .labelStyle(.iconOnly)
                .buttonStyle(.mgIcon)
                .disabled(!model.canRemoveRuntime(row.id))
                .help("Remove this version")
        case .notInstalled, .failed:
            if row.canImportGPTK {
                Button("Import…") { model.importGPTK(row.id) }
                    .buttonStyle(.mgSecondary).controlSize(.small)
            }
            SetUpButton(row: row)
        case .working(let phase, _):
            if phase != .deleting && phase != .cleaningUp {
                Button("Cancel") { model.cancel(row.id) }
                    .buttonStyle(.mgSecondary).controlSize(.small)
            }
        case .invalid(_, let removable):
            if removable {
                Button("Remove…", systemImage: "trash", action: remove)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.mgIcon)
                    .disabled(!model.canRemoveRuntime(row.id))
            }
        }
    }
}

private struct SetUpButton: View {
    @Environment(AppModel.self) private var model
    let row: RuntimeRow

    var body: some View {
        let retry = if case .failed = row.state { true } else { false }
        Button(retry ? String(localized: "Try Again") : String(localized: "Install"), systemImage: retry ? "arrow.clockwise" : "arrow.down.circle") {
            if model.runtimeCatalog != nil { model.useRuntimeVersion(row.id) } else { model.install(row.id) }
        }
        .buttonStyle(.mgSecondary)
        .controlSize(.small)
        .frame(minWidth: 84)
        .disabled(model.runtimeCatalog != nil && !model.canUseRuntimeVersion(row.id))
    }
}

struct InstallProgress: View {
    let row: RuntimeRow
    let showsVersion: Bool

    var body: some View {
        if case .working(let phase, let fraction) = row.state {
            let label = RuntimePhaseText.label(for: phase, fraction: fraction)
            VStack(alignment: .leading, spacing: 4) {
                Group {
                    if let fraction { ProgressView(value: fraction) } else { ProgressView().progressViewStyle(.linear) }
                }
                .frame(maxWidth: 260)
                Text(showsVersion ? StatusText.joined(label, DependencyText.name(row)) : label)
                    .detailStyle()
                    .monospacedDigit()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
        }
    }
}

struct StatusBadge: View {
    let title: String
    let tint: Color

    var body: some View {
        Text(title)
            .font(.caption.weight(.medium))
            .foregroundStyle(tint)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(tint.opacity(0.14), in: .capsule)
    }
}

/// One native SF Symbol per family, theme-tinted, centered in the fixed 28 pt
/// leading column so every row's title starts at the same x.
struct DependencyIcon: View {
    @Environment(\.appTheme) private var theme
    let familyID: String

    /// One line on what the library does for the games.
    static func purpose(_ familyID: String) -> LocalizedStringKey? {
        switch familyID {
        case "bundle-dxmt", "component-dxmt": "DirectX 11 on Metal, open source"
        case "bundle-d3dmetal", "component-d3dmetal": "Apple's DirectX on Metal, fastest"
        case "component-wine": "Runs the Windows games"
        case "component-jadeite": "Starts Star Rail and Honkai Impact 3rd under Wine"
        case "component-steamShim": "Starts Genshin and ZZZ under Wine"
        case "component-crypt32Fix": "Certificate fix for China editions"
        case "component-surroundAudio": "Surround and Spatial Audio"
        case "component-genshinFps": "Unlocks Genshin above 60 FPS"
        default: nil
        }
    }

    /// Falls back to the box when a symbol name does not resolve on this macOS.
    private var symbol: String {
        let name = switch familyID {
        case "bundle-dxmt", "component-dxmt": "square.stack.3d.up"
        case "bundle-d3dmetal", "component-d3dmetal": "cpu"
        case "component-wine": "wineglass"
        case "component-jadeite": "shield.lefthalf.filled"
        case "component-steamShim": "puzzlepiece.extension"
        case "component-crypt32Fix": "checkmark.seal"
        case "component-surroundAudio": "speaker.wave.3"
        case "component-genshinFps": "speedometer"
        default: "shippingbox"
        }
        return NSImage(systemSymbolName: name, accessibilityDescription: nil) == nil ? "shippingbox" : name
    }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .medium))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(theme.palette?.accent ?? .accentColor)
            .frame(width: 28)
            .accessibilityHidden(true)
    }
}

enum DependencyText {
    /// A graphics bundle names its layer, patch and Wine, so two versions never read alike.
    static func name(_ row: RuntimeRow) -> String {
        guard row.backend != nil, let build = RuntimeBuild(id: row.id) else { return display(row.summary ?? row.version) }
        let patch = build.patch.map { String(localized: "Patch \($0)") }
        return [build.graphics, patch, build.wineName].compactMap { $0 }.joined(separator: " · ")
    }
    /// The same without the Wine it runs on, for a line with little room.
    static func shortName(_ row: RuntimeRow) -> String {
        guard row.backend != nil, let build = RuntimeBuild(id: row.id) else { return name(row) }
        return [build.graphics, build.patch.map { String(localized: "Patch \($0)") }].compactMap { $0 }.joined(separator: " · ")
    }
    /// Catalog builds come from upstream MacGacha ("MacGacha Wine 11.22", "11.22-macgacha-1.2");
    /// show them under Gachapon's name. Source and license links keep the upstream origin.
    static func display(_ text: String) -> String {
        text.replacingOccurrences(of: "-macgacha-", with: " Gachapon ", options: .caseInsensitive)
            .replacingOccurrences(of: "MacGacha", with: "Gachapon", options: .caseInsensitive)
    }

    /// The license (or the consent label) shown in row tooltips.
    static func license(_ row: RuntimeRow) -> String {
        row.needsConsent ? String(localized: "Apple license") : row.licenseName
    }

    static func source(_ row: RuntimeRow) -> String {
        if case .installed(.importFromGPTK) = row.state { return String(localized: "Imported from Game Porting Toolkit") }
        return row.licenseName
    }

    static func download(_ row: RuntimeRow) -> String {
        let license = row.needsConsent ? String(localized: "Apple license") : row.licenseName
        guard let size = row.downloadSize, size > 0 else { return license }
        return StatusText.joined(String(localized: "About \(ByteSize.text(size)) to download"), license)
    }
}

enum RuntimePhaseText {
    static func label(for phase: OperationPhase, fraction: Double?) -> String {
        let percent = fraction.map { $0.formatted(.percent.precision(.fractionLength(0))) }
        switch phase {
        case .checkingSpace: return String(localized: "Checking free space…")
        case .staging:
            guard let percent else { return String(localized: "Downloading") }
            return String(localized: "Downloading \(percent)", comment: "The argument is a percentage, e.g. 42%")
        case .verifying:
            guard let percent else { return String(localized: "Verifying") }
            return String(localized: "Verifying \(percent)", comment: "The argument is a percentage, e.g. 42%")
        case .committing: return String(localized: "Installing…")
        case .deleting, .cleaningUp: return String(localized: "Finishing…")
        case .completed: return String(localized: "Done")
        case .failed: return String(localized: "Failed")
        case .cancelled: return String(localized: "Cancelled")
        }
    }
}

private extension RuntimeCategory {
    var title: String {
        switch self {
        case .runtimes: String(localized: "Runtimes", comment: "Dependencies category")
        case .compatibility: String(localized: "Compatibility", comment: "Dependencies category")
        case .extras: String(localized: "Extras", comment: "Dependencies category")
        }
    }
}

private extension View {
    func detailStyle() -> some View {
        font(.caption).foregroundStyle(.secondary)
    }
}

/// Keeps the text secondary while the icon carries the state's color.
struct TintedIconLabelStyle: LabelStyle {
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.foregroundStyle(tint)
            configuration.title
        }
    }
}

#Preview {
    DependenciesView()
        .environment(AppModel.preview())
        .frame(width: 720, height: 520)
}
