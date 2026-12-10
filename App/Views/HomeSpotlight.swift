// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import SwiftUI

/// A console-style home row: the focused game's key art fills the top of Home, the game
/// avatars run across it and the focused one grows; its name and one glass action sit below.
struct HomeSpotlight: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayTimeStore.self) private var playTime
    @Binding var page: Page
    let images: ArtImageCache
    @State private var focusedID: String?
    @Namespace private var namespace

    /// The most recently played game, else the first one.
    private var focused: LauncherGame {
        let games = model.visibleGames
        if let id = focusedID, let game = games.first(where: { $0.id == id }) { return game }
        return games.max { (playTime.records[$0.id]?.lastPlayed ?? .distantPast) < (playTime.records[$1.id]?.lastPlayed ?? .distantPast) }
            ?? games[0]
    }

    private var action: PrimaryAction {
        .resolve(model.games[focused.id] ?? GameState(status: .unknown), runtimesReady: model.runtimesReady,
            launch: model.launchState(for: focused.id), missingComponents: model.missingComponents(for: focused.id), rosetta: model.rosetta)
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
                    .contentTransition(.opacity)
                HStack(spacing: 12) {
                    primaryButton
                    Button { page = .game(focused.id) } label: {
                        Image(systemName: "slider.horizontal.3").frame(width: 44, height: 44)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .help("Game Settings")
                }
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity, minHeight: 220, maxHeight: .infinity, alignment: .bottomLeading)
        // The art sits behind the layout, so its aspect-fill size never moves the avatars or the buttons.
        .background { backdrop }
        .clipShape(.rect(cornerRadius: 28, style: .continuous))
        .animation(.smooth(duration: 0.35), value: focused.id)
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
    }

    private var tiles: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(model.visibleGames) { game in
                    let isFocused = game.id == focused.id
                    GameAvatarTile(game: game, art: model.gameArt[game.id], selected: isFocused, size: isFocused ? 84 : 60) {
                        if isFocused { page = .game(game.id) } else { focusedID = game.id }
                    }
                    .gamepadTarget("home-\(game.id)") { focusedID = game.id }
                    .help(game.name)
                    .accessibilityLabel(game.name)
                }
            }
        }
    }

    @ViewBuilder private var primaryButton: some View {
        let playable = action == .play
        Button {
            if playable { model.play(focused.id) } else { page = .game(focused.id) }
        } label: {
            Label(playable ? "Play" : "Open", systemImage: playable ? "play.fill" : "arrow.right")
                .font(.title3.weight(.semibold))
                .frame(minWidth: 140, minHeight: 44)
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.capsule)
        .disabled(playable && model.launchSlotOwner != nil)
        .keyboardShortcut(.defaultAction)
    }
}
