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


    var body: some View {
        // Two glass panels that fill the page: the help actions and the performance checklist.
        HStack(alignment: .top, spacing: 16) {
            actions
                .padding(18)
                .frame(width: 380)
                .frame(maxHeight: .infinity, alignment: .top)
                .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
            checklistSection
                .padding(18)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .pageBackground()
        .themedSurface()
        .navigationTitle("Help & Performance")
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .toolbar {
            ToolbarItem {
                Button("Settings", systemImage: "gearshape", action: openGameSettings)
            }
        }
    }

    /// The game's avatar over four glass action tiles.
    private var actions: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                GameAvatar(game: game, art: model.gameArt[game.id], size: 52)
                Text(game.name).font(.title3.weight(.semibold)).lineLimit(2)
            }
            GlassEffectContainer(spacing: 10) {
                Grid(horizontalSpacing: 10, verticalSpacing: 10) {
                    GridRow {
                        HelpTile(title: "Search the Web", symbol: "magnifyingglass") { open(searchURL) }
                        HelpTile(title: "Known Issues", symbol: "exclamationmark.bubble") { open(issuesURL) }
                    }
                    GridRow {
                        HelpTile(title: "Report a Problem", symbol: "square.and.pencil") { open(reportURL) }
                        HelpTile(title: "Copy System Info", symbol: copied ? "checkmark" : "doc.on.doc") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(systemInfo, forType: .string)
                            copied = true
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func open(_ url: URL?) { if let url { NSWorkspace.shared.open(url) } }

    private var checklistSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Performance checklist", systemImage: "gauge.with.dots.needle.67percent").font(.headline)
            let refresh = (model.connectedDisplays.first { $0.id == settings.display?.id } ?? model.connectedDisplays.first { $0.isMain })?.refreshRate
            let redirected = HostsCheck.current()
            // Two columns of wide rows: every name and value fits on one line.
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    row("Free space", symbol: "internaldrive", good: (freeBytes ?? .max) > 20_000_000_000) {
                        if let freeBytes { Text(freeBytes, format: .byteCount(style: .file)) } else { Text(verbatim: "–") }
                    }
                    row("Game Mode for games", symbol: "gamecontroller", good: model.gameModeEnabled) {
                        Text(model.gameModeEnabled ? "On" : "Off")
                    }
                }
                GridRow {
                    row("Graphics", symbol: "cpu", good: true) {
                        Text(verbatim: settings.backend == .d3dmetal ? "D3DMetal" : "DXMT")
                    }
                    row("Frame limit", symbol: "speedometer", good: true) {
                        if let limit = settings.frameLimit { Text(limit, format: .number) } else { Text("Off") }
                    }
                }
                GridRow {
                    row("Retina resolution", symbol: "display", good: !settings.retina) {
                        Text(settings.retina ? "On" : "Off")
                    }
                    row("Low Power Mode", symbol: "battery.50percent", good: !ProcessInfo.processInfo.isLowPowerModeEnabled) {
                        Text(ProcessInfo.processInfo.isLowPowerModeEnabled ? "On" : "Off")
                    }
                }
                GridRow {
                    row("Performance overlay", symbol: "chart.xyaxis.line", good: true) {
                        Text(settings.metalHUD ? "On" : "Off")
                    }
                    row("Memory", symbol: "memorychip", good: ProcessInfo.processInfo.physicalMemory >= 16 << 30) {
                        Text(Int64(ProcessInfo.processInfo.physicalMemory), format: .byteCount(style: .memory))
                    }
                }
                GridRow {
                    row("Display refresh", symbol: "display.2", good: settings.frameLimit.map { FrameLimitPolicy.applies(limit: $0, refreshRate: refresh) } ?? true) {
                        if let refresh { Text("\(Int(refresh.rounded())) Hz") } else { Text(verbatim: "–") }
                    }
                    row("Hosts file", symbol: "network", good: redirected.isEmpty) {
                        Text(redirected.isEmpty ? "Clean" : "\(redirected.count) blocked")
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func row<V: View>(_ title: LocalizedStringKey, symbol: String, good: Bool, @ViewBuilder value: () -> V) -> some View {
        // A glass row: symbol and name on the left, the value and its status on the right.
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.title3).foregroundStyle(.secondary).frame(width: 26)
            Text(title).font(.callout).lineLimit(1)
            Spacer(minLength: 8)
            value().font(.title3.weight(.semibold)).monospacedDigit().lineLimit(1)
            Image(systemName: good ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(good ? .green : .orange)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassEffect(.regular, in: .rect(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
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
                    .font(.largeTitle)
                    .symbolRenderingMode(.hierarchical)
                    .contentTransition(.symbolEffect(.replace))
                Text(title)
                    .font(.callout.weight(.medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(minHeight: 84)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 18, style: .continuous))
    }
}
