// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import LauncherCore
import SwiftUI

/// Gachapon's own library: the compiled shaders of every installed game, loaded before it starts.
struct ShaderCacheSection: View {
    @Environment(AppModel.self) private var model
    @AppStorage(ShaderCache.preloadKey) private var preloads = true
    @State private var sizes: [String: Int64] = [:]
    @State private var clearing: LauncherGame?

    private var games: [LauncherGame] { model.visibleGames.filter { model.gameRecord($0.id) != nil } }

    var body: some View {
        if !games.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Gachapon Shader Cache", systemImage: "bolt.horizontal").font(.headline)
                    Spacer()
                    Toggle("Load before playing", isOn: $preloads).toggleStyle(.mgSwitch).controlSize(.small)
                }
                ForEach(games) { game in
                    HStack(spacing: 10) {
                        GameAvatar(game: game, art: model.gameArt[game.id], size: 24)
                        Text(game.name).font(.callout).lineLimit(1)
                        Spacer(minLength: 8)
                        Text(verbatim: sizes[game.id].map { $0 > 0 ? ByteSize.text($0) : "–" } ?? "")
                            .font(.callout).monospacedDigit().foregroundStyle(.secondary)
                        Button("Clear…") { clearing = game }
                            .buttonStyle(.mgSecondary)
                            .controlSize(.small)
                            .disabled((sizes[game.id] ?? 0) == 0 || model.launchSlotOwner != nil)
                            .accessibilityLabel(Text("Clear shaders for \(game.name)"))
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
            .task(id: games.map(\.id) + [model.launchSlotOwner ?? ""]) { await measure() }
            .confirmationDialog(clearing.map { String(localized: "Clear shaders for \($0.name)?") } ?? "",
                isPresented: Binding(get: { clearing != nil }, set: { if !$0 { clearing = nil } }), presenting: clearing) { game in
                Button("Clear", role: .destructive) { Task { await clear(game) } }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("The game compiles them again, so its next session can stutter.")
            }
        }
    }

    private func measure() async {
        guard let cache = ShaderCache.system else { return }
        for game in games { if let definition = GameDefinition.find(game.id) { sizes[game.id] = await cache.size(for: definition) } }
    }

    private func clear(_ game: LauncherGame) async {
        // A game may have started while the question was open.
        guard model.launchSlotOwner == nil, let cache = ShaderCache.system, let definition = GameDefinition.find(game.id) else { return }
        do { try await cache.clear(definition) } catch { model.show(error) }
        await measure()
    }
}
