// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import HoYoPlayAPI

protocol GameArtProviding: Sendable {
    func cached() -> [String: GameArt]
    func loadCached() async -> [String: GameArt]
    func refresh() async -> [String: GameArt]
}

extension GameArtProviding {
    func loadCached() async -> [String: GameArt] { cached() }
}

extension GameArtService: GameArtProviding { }

struct EmptyGameArtProvider: GameArtProviding {
    func cached() -> [String: GameArt] { [:] }
    func refresh() async -> [String: GameArt] { [:] }
}
