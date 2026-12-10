// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import SwiftUI
import LauncherCore

// MARK: - Images

/// Decodes a cached image file off the main actor and fades it in when ready.
/// It always fills the space it's offered and never changes layout: an image's own size
/// must not push the window's controls around while art loads or games switch.
struct LocalImage: View {
    let url: URL
    @State private var image: NSImage?

    var body: some View {
        Color.clear
            .overlay {
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .clipped()
            .animation(.easeOut(duration: 0.25), value: image != nil)
            .task(id: url) { image = await Self.load(url) }
    }

    @concurrent private static func load(_ url: URL) async -> NSImage? {
        NSImage(contentsOf: url)
    }
}

// MARK: - Sidebar

/// The native sidebar: Home and the region's games, then the app's own pages.
/// ⌘0 opens Home and ⌘1–⌘9 pick a game; Settings stays in the app menu (⌘,).
struct GameSidebar: View {
    @Environment(AppModel.self) private var model
    @Binding var page: Page

    var body: some View {
        List(selection: Binding<Page?>(get: { page }, set: { if let new = $0 { page = new } })) {
            Section("Library") {
                row(.home, id: "rail-home") {
                    Label {
                        Text("Home")
                    } icon: {
                        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 20, height: 20)
                    }
                }
                ForEach(model.visibleGames) { game in
                    row(.game(game.id), id: "rail-\(game.id)") {
                        Label {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(game.name).lineLimit(1)
                                if let subtitle = model.statusSubtitle(for: game) {
                                    Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                        } icon: {
                            RailGameIcon(game: game, art: model.gameArt[game.id], badge: badge(for: game))
                        }
                    }
                    .help(Text(verbatim: help(for: game)))
                }
            }
            Section("Tools") {
                toolRow("Dependencies", symbol: "shippingbox", tool: .dependencies)
                toolRow("Help & Performance", symbol: "lifepreserver", tool: .support)
                toolRow("Diagnostics", symbol: "stethoscope", tool: .diagnostics)
            }
        }
        .listStyle(.sidebar)
        .background { shortcuts }
    }

    private func row<Content: View>(_ target: Page, id: String, @ViewBuilder content: () -> Content) -> some View {
        content()
            .tag(target)
            .gamepadTarget(id) { page = target }
    }

    private func toolRow(_ title: LocalizedStringKey, symbol: String, tool: Tool) -> some View {
        row(.tool(tool), id: "rail-tool-\(symbol)") { Label(title, systemImage: symbol) }
    }

    /// The tooltip carries the full status line.
    private func help(for game: LauncherGame) -> String {
        let subtitle = model.statusSubtitle(for: game)
        return subtitle.map { "\(game.name) — \($0)" } ?? game.name
    }

    /// ⌘0 opens Home; ⌘1…⌘9 pick a game without the pointer.
    private var shortcuts: some View {
        Group {
            Button("Home") { page = .home }
                .keyboardShortcut("0", modifiers: .command)
            ForEach(Array(model.visibleGames.prefix(9).enumerated()), id: \.element.id) { index, game in
                Button(game.name) { page = .game(game.id) }
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
            }
        }
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func badge(for game: LauncherGame) -> RailBadge {
        switch model.launchState(for: game.id) {
        case .running, .ready: return .playing
        case .starting, .recoveryNeeded: return .busy(nil)
        case .failed, nil: break
        }
        let state = model.games[game.id]
        if case .working(_, let fraction, _, _, _) = state?.activity { return .busy(fraction) }
        if state?.activity != nil { return .busy(nil) }
        if case .updateAvailable = state?.status { return .update }
        return .none
    }
}

extension AppModel {
    /// One short line for a game's state, shared by the sidebar and the Home cards.
    func statusSubtitle(for game: LauncherGame) -> String? {
        switch launchState(for: game.id) {
        case .running, .ready: return String(localized: "Playing")
        default: break
        }
        switch games[game.id]?.status {
        case .notInstalled: return String(localized: "Not installed")
        case .installed(let tag): return String(localized: "Version \(tag) · Installed", comment: "Game status; the argument is the game version")
        case .updateAvailable(_, let to): return String(localized: "Update to \(to)")
        case .paused: return String(localized: "Paused")
        default: return nil
        }
    }
}

private enum RailBadge: Equatable {
    case none, playing, update
    case busy(Double?)
}

private struct RailGameIcon: View {
    let game: LauncherGame
    let art: GameArt?
    let badge: RailBadge

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5, style: .continuous).fill(game.tint.opacity(0.25))
            if let url = art?.icon { LocalImage(url: url) }
        }
        .frame(width: 22, height: 22)
        .clipShape(.rect(cornerRadius: 5, style: .continuous))
        .overlay(alignment: .bottomTrailing) { cornerBadge }
    }

    /// The status dot/ring rides the icon's corner — the rail has no room for a trailing badge.
    @ViewBuilder private var cornerBadge: some View {
        switch badge {
        case .none: EmptyView()
        case .playing: badgeDot(.green)
        case .update: badgeDot(.orange)
        case .busy(let fraction):
            Group {
                if let fraction { ProgressView(value: fraction).progressViewStyle(.circular) }
                else { ProgressView() }
            }
            .controlSize(.mini)
            .offset(x: 2, y: 2)
        }
    }

    private func badgeDot(_ color: Color) -> some View {
        Circle().fill(color).frame(width: 10, height: 10).offset(x: 2, y: 2)
    }
}
