// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation

/// An update the banner offers. Its ID names the version, so closing it hides only that version.
enum UpdateNotice: Identifiable, Equatable {
    case app(version: String)
    case game(String, version: String)
    case dependency(String)

    var id: String {
        switch self {
        case .app(let version): "app-\(version)"
        case .game(let game, let version): "game-\(game)-\(version)"
        case .dependency(let id): "dependency-\(id)"
        }
    }
}

extension AppModel {
    /// Gachapon first, then the games, then what runs them. Nothing while a game or an operation runs.
    var updateNotices: [UpdateNotice] {
        guard !isBusyForUpdates else { return [] }
        let app = readyUpdateVersion.map { [UpdateNotice.app(version: $0)] } ?? []
        let updates = visibleGames.compactMap { game -> UpdateNotice? in
            guard case .updateAvailable(_, let version) = games[game.id]?.status else { return nil }
            return .game(game.id, version: version)
        }
        return app + updates + availableRuntimeUpdates.map { .dependency($0) }
    }
}
