// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import Charts
import Launch
import RuntimeManager
import SwiftUI

/// Help for one game, picked by its avatar: how it ran lately, a check of the settings that decide
/// performance, and searches for its problems. The Settings button opens its launch settings.
struct SupportView: View {
    @Environment(AppModel.self) private var model
    /// The game last open in the launcher; the avatars pick another.
    let initial: LauncherGame
    @State private var pickedID: String?
    @State private var editing = false
    @State private var copied = false

    private var game: LauncherGame { model.visibleGames.first { $0.id == pickedID } ?? initial }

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
        HStack(alignment: .top, spacing: 16) {
            card { actions }
                .frame(width: 280)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 16) {
                card { history }
                card { checklistSection }
                    .fixedSize(horizontal: false, vertical: true)
            }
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
                Button("Game Settings", systemImage: "slider.horizontal.3") { editing = true }
            }
        }
        .sheet(isPresented: $editing) { GameSettingsSheet(game: game) }
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
    }

    /// The games by avatar, then what helps with the picked one.
    private var actions: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                ForEach(model.visibleGames) { candidate in
                    let selected = candidate.id == game.id
                    Button { pickedID = candidate.id } label: {
                        GameAvatar(game: candidate, art: model.gameArt[candidate.id], size: 40)
                            .overlay {
                                RoundedRectangle(cornerRadius: 40 * 0.24, style: .continuous)
                                    .strokeBorder(Color.accentColor, lineWidth: selected ? 3 : 0)
                            }
                            .opacity(selected ? 1 : 0.6)
                    }
                    .buttonStyle(.mgPlain)
                    .gamepadTarget("help-\(candidate.id)") { pickedID = candidate.id }
                    .help(candidate.name)
                    .accessibilityLabel(candidate.name)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Text(game.name).font(.title3.weight(.semibold)).lineLimit(1)
            VStack(spacing: 8) {
                HelpRow(title: "Search the Web", symbol: "magnifyingglass") { open(searchURL) }
                HelpRow(title: "Known Issues", symbol: "exclamationmark.bubble") { open(issuesURL) }
                HelpRow(title: "Report a Problem", symbol: "square.and.pencil") { open(reportURL) }
                HelpRow(title: "Copy System Info", symbol: copied ? "checkmark" : "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(systemInfo, forType: .string)
                    copied = true
                }
            }
        }
    }

    /// The latest measured sessions, oldest first, in the color of its graphics setup.
    @ViewBuilder private var history: some View {
        let samples = Array(model.performanceSamples.filter { $0.game == game.id }.suffix(12))
        let top = max(70, (samples.map(\.fps).max() ?? 0) + 12)
        VStack(alignment: .leading, spacing: 12) {
            Label("Performance", systemImage: "chart.bar.xaxis").font(.headline)
            if samples.isEmpty {
                Text("No session logs yet").foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Chart(Array(samples.enumerated()), id: \.offset) { index, sample in
                    BarMark(x: .value("Day", String(index)), y: .value("Frames per second", sample.fps), width: .fixed(28))
                        .foregroundStyle(by: .value("Graphics", GameEngine.labeled(sample.backend).map(CrossArchSheet.name) ?? RuntimeSetupSheet.name(GraphicsSetup(
                            backend: RuntimeBackend(rawValue: sample.backend) ?? .d3dmetal, directX12: sample.directX12 ?? false))))
                        .cornerRadius(4)
                }
                .chartXScale(domain: (0 ..< max(samples.count, 8)).map(String.init))
                .chartXAxis {
                    AxisMarks(values: samples.indices.map(String.init)) { value in
                        if let index = value.as(String.self).flatMap(Int.init), samples.indices.contains(index) {
                            AxisValueLabel {
                                VStack(spacing: 2) {
                                    Text(samples[index].fps, format: .number.precision(.fractionLength(0)))
                                        .font(.callout.weight(.semibold)).monospacedDigit().foregroundStyle(Color.primary)
                                    Text(samples[index].date, format: .dateTime.day().month(.defaultDigits))
                                }
                            }
                        }
                    }
                }
                .chartYAxis { AxisMarks(position: .leading, values: [30.0, 60, 90, 120].filter { $0 < top }) }
                .chartYScale(domain: 0...top)
                .chartLegend(position: .top, alignment: .trailing)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func open(_ url: URL?) { if let url { NSWorkspace.shared.open(url) } }

    private var checklistSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Performance checklist", systemImage: "gauge.with.dots.needle.67percent").font(.headline)
            let refresh = (model.connectedDisplays.first { $0.id == settings.display?.id } ?? model.connectedDisplays.first { $0.isMain })?.refreshRate
            let redirected = HostsCheck.current()
            // Two columns of wide rows: every name and value fits on one line.
            Grid(horizontalSpacing: 28, verticalSpacing: 0) {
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
        }
    }

    private func row<V: View>(_ title: LocalizedStringKey, symbol: String, good: Bool, @ViewBuilder value: () -> V) -> some View {
        // Symbol and name on the left, the value and its status on the right, a hairline above.
        HStack(spacing: 12) {
            Image(systemName: symbol).foregroundStyle(.secondary).frame(width: 24)
            Text(title).font(.callout).lineLimit(1)
            Spacer(minLength: 8)
            value().font(.callout.weight(.semibold)).monospacedDigit().lineLimit(1)
            Image(systemName: good ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(good ? .green : .orange)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: 36)
        .overlay(alignment: .top) { Divider() }
        .accessibilityElement(children: .combine)
    }
}

/// A list-style button: a symbol and its title in one wide row.
private struct HelpRow: View {
    let title: LocalizedStringKey
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .symbolRenderingMode(.hierarchical)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 22)
                Text(title).font(.callout.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 42)
            .contentShape(.rect)
        }
        .buttonStyle(.mgPlain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 14, style: .continuous))
    }
}
