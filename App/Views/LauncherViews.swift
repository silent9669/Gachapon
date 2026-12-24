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
            .motionAnimation(.easeOut(duration: 0.25), value: image != nil)
            .task(id: url) { image = await Self.load(url) }
    }

    @concurrent private static func load(_ url: URL) async -> NSImage? {
        NSImage(contentsOf: url)
    }
}

// MARK: - Sidebar

/// Horizontal navigation on one floating Liquid Glass capsule at the bottom of the window: Home, the region's
/// game avatars, then the app's pages and Settings. The accent-tinted selection morphs between
/// items (one `glassEffectID`). ⌘0 opens Home and ⌘1–⌘9 pick a game.
struct TopBar: View {
    @Environment(AppModel.self) private var model
    @Binding var page: Page
    @Namespace private var namespace
    @State private var hovered: String?

    var body: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 2) {
                item(.home, id: "rail-home", label: Text("Home")) { symbol("house") }
                separator
                ForEach(model.visibleGames) { game in
                    item(.game(game.id), id: "rail-\(game.id)", label: Text(verbatim: game.name)) {
                        GameAvatar(game: game, art: model.gameArt[game.id], size: 40)
                            .overlay(alignment: .bottomTrailing) { RailBadgeView(badge: badge(for: game)).offset(x: 3, y: 3) }
                    }
                }
                separator
                item(.tool(.play), id: "rail-tool-slider", label: Text("Play Settings")) { symbol("slider.horizontal.3") }
                item(.tool(.dependencies), id: "rail-tool-shippingbox", label: Text("Dependencies")) { symbol("shippingbox") }
                item(.tool(.support), id: "rail-tool-lifepreserver", label: Text("Help & Performance")) { symbol("lifepreserver") }
                item(.tool(.diagnostics), id: "rail-tool-stethoscope", label: Text("Diagnostics")) { symbol("stethoscope") }
                SettingsLink { symbol("gearshape").frame(width: 58, height: 52).contentShape(.rect) }
                    .buttonStyle(.mgPlain)
                    .accessibilityLabel("Settings")
                    .modifier(HoverName(id: "settings", label: Text("Settings"), hovered: $hovered))
            }
            .padding(6)
            .glassEffect(.regular, in: .capsule)
        }
        .motionAnimation(.spring(duration: 0.4, bounce: 0.2), value: page)
        .background { shortcuts }
    }

    private var separator: some View {
        Capsule().fill(.primary.opacity(0.15)).frame(width: 1, height: 18).padding(.horizontal, 4)
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 22, weight: .medium)).symbolRenderingMode(.hierarchical)
    }

    private func item<Icon: View>(_ target: Page, id: String, label: Text, @ViewBuilder icon: () -> Icon) -> some View {
        let selected = page == target
        return Button { page = target } label: {
            // The chosen item names itself on a pill that slides to it and fits its name.
            HStack(spacing: 8) {
                icon()
                    .symbolVariant(selected ? .fill : .none)
                    .scaleEffect(selected ? 1.08 : 1)
                    .shadow(color: .primary.opacity(selected ? 0.3 : 0), radius: 8)
                if selected {
                    label.font(.callout.weight(.semibold)).lineLimit(1).fixedSize()
                        .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .leading)))
                }
            }
                .opacity(selected ? 1 : 0.7)
                .padding(.leading, selected ? 8 : 0)
                .padding(.trailing, selected ? 16 : 0)
                .frame(minWidth: 58, minHeight: 52)
                .background {
                    if selected {
                        Capsule()
                            .fill(.primary.opacity(0.1))
                            .overlay(Capsule().strokeBorder(.primary.opacity(0.12), lineWidth: 0.5))
                            .matchedGeometryEffect(id: "selection", in: namespace)
                    }
                }
                .contentShape(.capsule)
                .motionAnimation(.spring(duration: 0.35, bounce: 0.3), value: selected)
        }
        .buttonStyle(.mgPlain)
        .uiSound(.page)
        .gamepadTarget(id) { page = target }
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .modifier(HoverName(id: id, label: label, hovered: selected ? .constant(nil) : $hovered))
    }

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

/// The item's name on a small glass capsule above it while the pointer rests on it.
struct HoverName: ViewModifier {
    let id: String
    let label: Text
    @Binding var hovered: String?
    /// Items near the top of the window show their name below them instead.
    var below = false

    func body(content: Content) -> some View {
        content
            .onHover { inside in
                if inside { hovered = id } else if hovered == id { hovered = nil }
            }
            .overlay(alignment: below ? .bottom : .top) {
                if hovered == id {
                    label
                        .font(.callout.weight(.medium))
                        .fixedSize()
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .glassEffect(.regular, in: .capsule)
                        .offset(y: below ? 40 : -50)
                        .transition(.opacity.combined(with: .offset(y: below ? -6 : 6)))
                        .allowsHitTesting(false)
                }
            }
            .motionAnimation(.easeOut(duration: 0.15), value: hovered == id)
    }
}

/// A game's HoYoPlay icon as a continuous-corner squircle, tinted while the icon loads.
struct GameAvatar: View {
    let game: LauncherGame
    let art: GameArt?
    var size: CGFloat = 26

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous).fill(game.tint.opacity(0.3))
            if let url = art?.icon { LocalImage(url: url) }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: size * 0.24, style: .continuous))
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

enum RailBadge: Equatable {
    case none, playing, update
    case busy(Double?)
}

/// A game's avatar on Liquid Glass; the selected tile is tinted with the accent colour.
struct GameAvatarTile: View {
    let game: LauncherGame
    let art: GameArt?
    var badge: RailBadge = .none
    var selected = false
    var size: CGFloat = 44
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous).fill(game.tint.opacity(0.3))
                if let url = art?.icon { LocalImage(url: url) }
            }
            .frame(width: size - 8, height: size - 8)
            .clipShape(.rect(cornerRadius: size * 0.22, style: .continuous))
            .padding(4)
            .glassEffect(selected ? .regular.tint(.accentColor.opacity(0.45)).interactive() : .regular.interactive(),
                in: .rect(cornerRadius: size * 0.28, style: .continuous))
            .overlay(alignment: .bottomTrailing) { RailBadgeView(badge: badge) }
            .scaleEffect(hovered ? 1.05 : 1)
            .motionAnimation(.spring(duration: 0.25), value: hovered)
        }
        .buttonStyle(.mgPlain)
        .onHover { hovered = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct RailBadgeView: View {
    let badge: RailBadge
    var body: some View {
        switch badge {
        case .none: EmptyView()
        case .playing: Circle().fill(.green).frame(width: 11, height: 11).overlay(Circle().stroke(.background, lineWidth: 2))
        case .update: Circle().fill(.orange).frame(width: 11, height: 11).overlay(Circle().stroke(.background, lineWidth: 2))
        case .busy(let fraction):
            Group {
                if let fraction { ProgressView(value: fraction).progressViewStyle(.circular) } else { ProgressView() }
            }
            .controlSize(.mini)
        }
    }
}
