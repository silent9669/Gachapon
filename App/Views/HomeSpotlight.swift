// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import SwiftUI

/// A console-style home row: the focused game's key art fills the top of Home, the game
/// avatars run across it and the focused one grows; clicking it again opens the game.
struct HomeSpotlight: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayTimeStore.self) private var playTime
    @Environment(\.motionReduced) private var reduced
    @Binding var page: Page
    let images: ArtImageCache
    @State private var focusedID: String?
    @State private var hovered: String?
    @State private var inside = false
    @Environment(\.gamepadFocus) private var gamepadFocus

    private struct Rotation: Equatable {
        let game: String
        let paused: Bool
    }

    private var action: PrimaryAction {
        .resolve(model.games[focused.id] ?? GameState(status: .unknown), runtimesReady: model.runtimesReady,
            launch: model.launchState(for: focused.id), missingComponents: model.missingComponents(for: focused.id), rosetta: model.rosetta)
    }

    @ViewBuilder private var label: some View {
        switch action {
        case .play: Label("Play", systemImage: "play.fill")
        case .playing, .launching: Label("Playing", systemImage: "gamecontroller.fill")
        case .install: Label("Install", systemImage: "arrow.down.circle")
        case .update(let tag): Label("Update to \(tag)", systemImage: "arrow.down.circle")
        default: Label("Open", systemImage: "arrow.right")
        }
    }

    /// Opens the game's page, which shows the launch and holds every other action, and starts a game that's ready.
    private func primary() {
        let id = focused.id, plays = action == .play && model.launchSlotOwner == nil
        page = .game(id)
        if plays { model.play(id) }
    }

    /// The most recently played game, else the first one.
    private var focused: LauncherGame {
        let games = model.visibleGames
        if let id = focusedID, let game = games.first(where: { $0.id == id }) { return game }
        return games.max { (playTime.records[$0.id]?.lastPlayed ?? .distantPast) < (playTime.records[$1.id]?.lastPlayed ?? .distantPast) }
            ?? games[0]
    }

    private var keyArt: NSImage? {
        images.image(model.gameArt[focused.id]?.backgrounds.first { $0.image != nil }?.image)
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 18) {
                tiles
                Spacer(minLength: 0)
                Text(focused.name)
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.4), radius: 8)
                    .id(focused.id)
                    .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
                Button(action: primary) {
                    label.font(.headline).padding(.horizontal, 10).frame(minHeight: 36)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .gamepadTarget("primary", action: primary)
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity, minHeight: 220, maxHeight: .infinity, alignment: .bottomLeading)
        // The art sits behind the layout, so its aspect-fill size never moves the avatars.
        .background { backdrop }
        .clipShape(.rect(cornerRadius: 28, style: .continuous))
        .motionAnimation(.smooth(duration: 0.35), value: focused.id)
        .contentShape(.rect(cornerRadius: 28, style: .continuous))
        .onHover { inside = $0 }
        // Rotates to the next game every five seconds; picking one restarts the timer. Reduced
        // motion (or a running game) keeps the focused game still, and so does a pointer or a
        // controller on it: Play must never start the game that just rotated in.
        .task(id: Rotation(game: focused.id, paused: reduced || inside || gamepadFocus?.visible == true)) {
            guard !reduced, !inside, gamepadFocus?.visible != true else { return }
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            let games = model.visibleGames
            guard let index = games.firstIndex(where: { $0.id == focused.id }), games.count > 1 else { return }
            focusedID = games[(index + 1) % games.count].id
        }
    }

    @ViewBuilder private var backdrop: some View {
        ZStack {
            LinearGradient(colors: [focused.tint.opacity(0.9), focused.tint.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)
            if let keyArt {
                Image(nsImage: keyArt).resizable().aspectRatio(contentMode: .fill)
                    .transition(.opacity)
                    .id(focused.id)
            }
            LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
        }
        .accessibilityHidden(true)
        // Clipping hides the overflowing art but keeps it clickable, over the cards below too.
        .allowsHitTesting(false)
    }

    /// Avatars across the art; the focused one grows with a white ring, and a click on it opens the game.
    private var tiles: some View {
        HStack(alignment: .center, spacing: 14) {
            ForEach(model.visibleGames) { game in
                let isFocused = game.id == focused.id
                Button {
                    if isFocused { page = .game(game.id) } else { focusedID = game.id }
                } label: {
                    GameAvatar(game: game, art: model.gameArt[game.id], size: isFocused ? 76 : 56)
                        .overlay {
                            RoundedRectangle(cornerRadius: (isFocused ? 76 : 56) * 0.24, style: .continuous)
                                .strokeBorder(.white.opacity(isFocused ? 0.95 : 0), lineWidth: 3)
                        }
                        .shadow(color: .black.opacity(isFocused ? 0.45 : 0.25), radius: isFocused ? 14 : 6, y: 4)
                        .opacity(isFocused ? 1 : 0.75)
                }
                .buttonStyle(.plain)
                .gamepadTarget("home-\(game.id)") { focusedID = game.id }
                .modifier(HoverName(id: game.id, label: Text(verbatim: game.name), hovered: $hovered, below: true))
                .accessibilityLabel(game.name)
            }
        }
        .motionAnimation(.spring(duration: 0.45, bounce: 0.3), value: focused.id)
    }
}
