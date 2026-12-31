// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import RuntimeManager
import SwiftUI

/// Every version of one graphics layer (DXMT or D3DMetal): the newest, the one games use, the
/// recommended and the installed ones, then the older ones on request. Each row does one thing at its right edge.
struct GraphicsVersionsCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.motionReduced) private var reduced
    let group: RuntimeVersionGroup
    @State private var showsAll = false
    @State private var removing: RuntimeRow?
    @State private var details: RuntimeRow?

    private var active: RuntimeRow? { group.active(selected: model.runtimeIsSelected, hasCatalog: model.runtimeCatalog != nil) }

    private func isOlder(_ row: RuntimeRow) -> Bool {
        group.isFolded(row, active: active?.id, recommended: model.runtimeIsRecommended)
    }

    var body: some View {
        let rows = group.newestFirst, older = rows.filter(isOlder)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                DependencyIcon(familyID: group.id)
                VStack(alignment: .leading, spacing: 1) {
                    Text(group.rows[0].kindName).font(.title3.weight(.semibold))
                    if let purpose = DependencyIcon.purpose(group.id) {
                        Text(purpose).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                UsedByIcons(familyID: group.id, stacks: false)
            }
            .padding(.bottom, 8)
            ForEach(rows.filter { !isOlder($0) }) { line($0) }
            if !older.isEmpty {
                Button { showsAll.toggle() } label: {
                    HStack(spacing: 6) {
                        Text("Other Versions")
                        Text(older.count, format: .number).foregroundStyle(.tertiary)
                        Image(systemName: "chevron.down").font(.caption2.weight(.bold)).rotationEffect(.degrees(showsAll ? 180 : 0))
                        Spacer(minLength: 0)
                    }
                    .font(.callout).foregroundStyle(.secondary)
                    .padding(.horizontal, 10).frame(minHeight: 30).contentShape(.rect)
                }
                .buttonStyle(.mgPlain)
                if showsAll { ForEach(older) { line($0) } }
            }
        }
        .animation(reduced ? nil : .smooth(duration: 0.22), value: showsAll)
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
        .confirmationDialog(removalTitle, isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })) {
            Button("Remove", role: .destructive) {
                if let removing { Task { await model.remove(removing.id) } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if removing?.id == active?.id { Text("Games that use this version won't start until you install it again.") }
        }
        .sheet(item: $details) { DependencyDetails(group: group, active: $0, size: nil) }
    }

    private func line(_ row: RuntimeRow) -> some View {
        GraphicsVersionRow(row: row, isActive: row.id == active?.id, isLatest: group.rows.count > 1 && row.id == group.newestFirst.first?.id,
            remove: { removing = row }, details: { details = row })
    }

    private var removalTitle: String {
        guard let removing else { return "" }
        return String(localized: "Remove \(removing.kindName) \(DependencyText.name(removing))?")
    }
}

private struct GraphicsVersionRow: View {
    @Environment(AppModel.self) private var model
    let row: RuntimeRow
    let isActive: Bool
    let isLatest: Bool
    let remove: () -> Void
    let details: () -> Void
    @State private var size: Int64?

    private var build: RuntimeBuild? { RuntimeBuild(id: row.id) }
    private var isInstalled: Bool { if case .installed = row.state { true } else { false } }
    private var isPinned: Bool { model.runtimeIsPinned(row.id) }
    private var folder: URL? { model.installedBundles[row.id]?.root }
    private var canUse: Bool { model.runtimeCatalog == nil || model.canUseRuntimeVersion(row.id) }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isActive ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(isActive ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                // In a narrow window the badges move below the version instead of cutting it off.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) { version; badges }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) { version }
                        HStack(spacing: 6) { badges }
                    }
                }
                .lineLimit(1)
                if case .working = row.state { InstallProgress(row: row, showsVersion: false) } else { caption }
            }
            .layoutPriority(1)
            Spacer(minLength: 6)
            action
            menu
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(isActive ? AnyShapeStyle(.tint.opacity(0.1)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .task(id: folder) {
            size = nil
            if let folder { size = await FolderSize.measure(folder) }
        }
    }

    @ViewBuilder private var version: some View {
        Text(verbatim: build?.graphics ?? DependencyText.name(row)).font(.callout.weight(.semibold)).monospacedDigit()
        if let patch = build?.patch { Text("Patch \(patch)").font(.callout).monospacedDigit() }
    }

    @ViewBuilder private var badges: some View {
        // A selected version that isn't on disk is what Install puts back, not what games use.
        if isActive && isInstalled { StatusBadge(title: String(localized: "In use"), tint: .green) }
        if isPinned { StatusBadge(title: String(localized: "Pinned"), tint: .orange) }
        if isLatest { StatusBadge(title: String(localized: "Latest"), tint: .secondary) }
        if model.runtimeIsRecommended(row.id) { StatusBadge(title: String(localized: "Recommended"), tint: .accentColor) }
    }

    @ViewBuilder private var caption: some View {
        Group {
            switch row.state {
            case .failed(let message): Text(verbatim: message).foregroundStyle(.red)
            case .invalid(let reason, _): Text("Damaged: \(reason)").foregroundStyle(.red)
            default:
                let bytes = isInstalled ? size : row.downloadSize
                let wine = build?.wineName ?? row.licenseName
                Text(verbatim: bytes.flatMap { $0 > 0 ? StatusText.joined(wine, ByteSize.text($0)) : nil } ?? wine).foregroundStyle(.secondary)
            }
        }
        .font(.caption).monospacedDigit().lineLimit(1)
    }

    @ViewBuilder private var action: some View {
        switch row.state {
        case .installed where isActive: EmptyView()
        case .installed: button("Use", symbol: "checkmark", enabled: canUse)
        case .notInstalled:
            // An update keeps its name even though it is only a download and a switch.
            if model.availableRuntimeUpdates.contains(row.id) {
                button("Update", symbol: "arrow.down.circle", enabled: canUse)
            } else {
                button("Install", symbol: "arrow.down.circle", enabled: canUse)
            }
        case .failed: button("Try Again", symbol: "arrow.clockwise", enabled: canUse)
        case .working(let phase, _):
            if phase != .deleting && phase != .cleaningUp {
                Button("Cancel") { model.cancel(row.id) }.buttonStyle(.mgSecondary)
            }
        case .invalid(_, let removable):
            if removable { Button("Remove…", action: remove).buttonStyle(.mgDestructive).disabled(!model.canRemoveRuntime(row.id)) }
        }
    }

    private func button(_ title: LocalizedStringKey, symbol: String, enabled: Bool) -> some View {
        Button(title, systemImage: symbol) { if model.runtimeCatalog != nil { model.useRuntimeVersion(row.id) } else { model.install(row.id) } }
            .buttonStyle(.mgSecondary)
            .disabled(!enabled)
            .help(String(localized: "Use \(DependencyText.name(row)) for every game"))
    }

    private var menu: some View {
        Menu {
            Button("Details…", systemImage: "info.circle", action: details)
            if isActive && model.runtimeCatalog != nil {
                if !isPinned {
                    Button("Keep This Version", systemImage: "pin") { model.useRuntimeVersion(row.id, pinned: true) }.disabled(!canUse)
                } else if model.runtimeIsRecommended(row.id) {
                    Button("Unpin", systemImage: "pin.slash") { model.useRuntimeVersion(row.id) }.disabled(!canUse)
                }
            }
            if row.canImportGPTK && !isInstalled {
                Button("Import…", systemImage: "square.and.arrow.down") { model.importGPTK(row.id) }
            }
            if let folder {
                Button("Show in Finder", systemImage: "folder") { NSWorkspace.shared.activateFileViewerSelecting([folder]) }
                Divider()
                Button("Remove…", systemImage: "trash", role: .destructive, action: remove).disabled(!model.canRemoveRuntime(row.id))
            }
        } label: {
            Image(systemName: "ellipsis").frame(width: 26, height: 26).glassEffect(.regular.interactive(), in: .circle).contentShape(.circle)
        }
        .glassMenu()
        .accessibilityLabel("More actions")
        .help("More actions")
    }
}

#Preview {
    HStack(alignment: .top) {
        ForEach(RuntimeVersionGroup.group(AppModel.preview().rows).filter { $0.category == .runtimes }) { GraphicsVersionsCard(group: $0) }
    }
    .padding()
    .environment(AppModel.preview())
    .frame(width: 1000, height: 400)
}
