// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import LauncherCore
import SwiftUI

/// Home's daily corner: each Global game's HoYoLAB check-in and its active codes. A code
/// opens the official redemption page prefilled; codes not opened yet carry a dot.
struct CodesSection: View {
    @Environment(AppModel.self) private var model

    private var games: [(LauncherGame, GameDefinition)] {
        model.visibleGames.compactMap { game in
            GameDefinition.find(game.id).flatMap { GameLinks.checkIn($0) == nil ? nil : (game, $0) }
        }
    }

    var body: some View {
        if !games.isEmpty {
            Section {
                ForEach(games, id: \.0.id) { game, definition in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            GameAvatar(game: game, art: model.gameArt[game.id], size: 28)
                            Text(game.name).font(.headline)
                            Spacer()
                            if let url = GameLinks.checkIn(definition) {
                                Button("Daily Check-In", systemImage: "calendar.badge.checkmark") { NSWorkspace.shared.open(url) }
                                    .buttonStyle(.glass)
                                    .controlSize(.small)
                            }
                        }
                        let codes = model.redeemCodes.codes[definition.family] ?? []
                        if !codes.isEmpty {
                            FlowChips(codes: codes, isNew: model.redeemCodes.isNew) { code in
                                model.redeemCodes.markSeen(code)
                                if let url = GameLinks.redeem(definition, code: code) { NSWorkspace.shared.open(url) }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                HStack {
                    Text("Redeem Code")
                    Spacer()
                    Button("Refresh", systemImage: "arrow.clockwise") { Task { await model.redeemCodes.refresh(force: true) } }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                }
            }
            .task { await model.redeemCodes.refresh() }
        }
    }
}

/// Code capsules that wrap onto new lines.
private struct FlowChips: View {
    let codes: [String]
    let isNew: (String) -> Bool
    let open: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(codes, id: \.self) { code in
                Button { open(code) } label: {
                    HStack(spacing: 6) {
                        if isNew(code) { Circle().fill(.orange).frame(width: 7, height: 7) }
                        Text(verbatim: code).font(.callout.monospaced()).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, minHeight: 28)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .capsule)
                .help(code)
            }
        }
    }
}
