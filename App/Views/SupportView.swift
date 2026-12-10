// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import Launch
import RuntimeManager
import SwiftUI

/// Help for the selected game: web searches for its problems and a check of the settings that decide performance.
/// Nothing here changes a setting. The Settings button opens the place where they can be changed.
struct SupportView: View {
    @Environment(AppModel.self) private var model
    let game: LauncherGame
    let openGameSettings: () -> Void
    @State private var copied = false

    private var settings: LaunchSettings { model.launchSettings(for: game.id) }

    /// Space left where games install. Games under 20 GB free can't update in one go.
    private var freeBytes: Int64? {
        // The install folder may not exist yet, so ask the nearest folder that does.
        var url = model.installRoot
        while !FileManager.default.fileExists(atPath: url.path), url.path != "/" { url.deleteLastPathComponent() }
        return try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage
    }

    private var searchURL: URL? {
        var parts = URLComponents(string: "https://duckduckgo.com/")
        parts?.queryItems = [URLQueryItem(name: "q", value: "\(game.name) Mac Wine D3DMetal DXMT problem")]
        return parts?.url
    }

    /// Plain facts for a bug report: no paths, names or account details.
    private var systemInfo: String {
        var chip = [CChar](repeating: 0, count: 128)
        var size = chip.count
        let brand = sysctlbyname("machdep.cpu.brand_string", &chip, &size, nil, 0) == 0
            ? String(decoding: chip.prefix(while: { $0 != 0 }).map { UInt8(bitPattern: $0) }, as: UTF8.self) : "unknown"
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let status: String = switch model.games[game.id]?.status {
        case .installed(let tag): "installed \(tag)"
        case .updateAvailable(let from, let to): "installed \(from), update \(to) available"
        case .notInstalled: "not installed"
        default: "other"
        }
        let s = settings
        return """
            \(Brand.appName) \(version)
            macOS \(ProcessInfo.processInfo.operatingSystemVersionString)
            Chip: \(brand)
            Memory: \(ByteCountFormatter.string(fromByteCount: Int64(ProcessInfo.processInfo.physicalMemory), countStyle: .memory))
            Low Power Mode: \(ProcessInfo.processInfo.isLowPowerModeEnabled ? "on" : "off")
            Game: \(game.id), \(status)
            Backend: \(s.backend.rawValue), frame limit: \(s.frameLimit.map(String.init) ?? "off"), retina: \(s.retina), DirectX 12: \(s.directX12)
            Game Mode: \(model.gameModeEnabled), overlay: \(s.metalHUD), compatibility patches: \(s.compatibilityPatches)
            """
    }

    private var reportURL: URL? {
        var parts = URLComponents(url: Brand.sourceURL.appending(path: "issues/new"), resolvingAgainstBaseURL: false)
        parts?.queryItems = [URLQueryItem(name: "body", value: "What happened:\n\n\n```\n\(systemInfo)\n```")]
        return parts?.url
    }

    private var issuesURL: URL? {
        var parts = URLComponents(url: Brand.sourceURL.appending(path: "issues"), resolvingAgainstBaseURL: false)
        parts?.queryItems = [URLQueryItem(name: "q", value: game.name)]
        return parts?.url
    }

    @State private var width: CGFloat = 1200

    var body: some View {
        Group {
            if width >= 1000 {
                HStack(alignment: .top, spacing: 0) {
                    ScrollView { actions.padding(20) }
                        .frame(width: 400)
                    Form { checklistSection }
                        .formStyle(.grouped)
                }
            } else {
                Form {
                    Section { actions }
                    checklistSection
                }
                .formStyle(.grouped)
            }
        }
        .pageBackground()
        .themedSurface()
        .navigationTitle("Help & Performance")
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .toolbar {
            ToolbarItem {
                Button("Settings", systemImage: "gearshape", action: openGameSettings)
            }
        }
    }

    /// The game's avatar over four glass action tiles.
    private var actions: some View {
        VStack(spacing: 16) {
            GameAvatarTile(game: game, art: model.gameArt[game.id], size: 72) {}
                .allowsHitTesting(false)
                .accessibilityLabel(game.name)
            GlassEffectContainer(spacing: 10) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    HelpTile(title: "Search the Web", symbol: "magnifyingglass") { open(searchURL) }
                    HelpTile(title: "Known Issues", symbol: "exclamationmark.bubble") { open(issuesURL) }
                    HelpTile(title: "Report a Problem", symbol: "square.and.pencil") { open(reportURL) }
                    HelpTile(title: "Copy System Info", symbol: copied ? "checkmark" : "doc.on.doc") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(systemInfo, forType: .string)
                        copied = true
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func open(_ url: URL?) { if let url { NSWorkspace.shared.open(url) } }

    private var checklistSection: some View {
        Section("Performance checklist") {
                row("Free on this volume", symbol: "internaldrive", good: (freeBytes ?? .max) > 20_000_000_000) {
                    if let freeBytes { Text(freeBytes, format: .byteCount(style: .file)) } else { Text(verbatim: "–") }
                }
                row("Game Mode for games", symbol: "gamecontroller", good: model.gameModeEnabled) {
                    Text(model.gameModeEnabled ? "On" : "Off")
                }
                row("Graphics", symbol: "cpu", good: true) {
                    Text(verbatim: settings.backend == .d3dmetal ? "D3DMetal" : "DXMT")
                }
                row("Frame limit", symbol: "speedometer", good: true) {
                    if let limit = settings.frameLimit { Text(limit, format: .number) } else { Text("Off") }
                }
                row("Retina resolution", symbol: "display", good: !settings.retina) {
                    Text(settings.retina ? "On" : "Off")
                }
                row("Low Power Mode", symbol: "battery.50percent", good: !ProcessInfo.processInfo.isLowPowerModeEnabled) {
                    Text(ProcessInfo.processInfo.isLowPowerModeEnabled ? "On" : "Off")
                }
                row("Performance overlay", symbol: "chart.xyaxis.line", good: true) {
                    Text(settings.metalHUD ? "On" : "Off")
                }
            }
    }

    private func row<V: View>(_ title: LocalizedStringKey, symbol: String, good: Bool, @ViewBuilder value: () -> V) -> some View {
        LabeledContent {
            HStack(spacing: 6) {
                value()
                Image(systemName: good ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(good ? .green : .orange)
                    .accessibilityHidden(true)
            }
        } label: {
            Label(title, systemImage: symbol)
        }
    }
}

/// A square Liquid Glass button: an SF Symbol over its title.
private struct HelpTile: View {
    let title: LocalizedStringKey
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .contentTransition(.symbolEffect(.replace))
                Text(title)
                    .font(.callout.weight(.medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 84)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 18, style: .continuous))
    }
}
