// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import HoYoPlayAPI

protocol GameEventsProviding: Sendable {
    func cached() -> [String: GameEventsSnapshot]
    func loadCached() async -> [String: GameEventsSnapshot]
    func refresh() async -> [String: GameEventsSnapshot]
}

extension GameEventsService: GameEventsProviding { }

struct EmptyGameEventsProvider: GameEventsProviding {
    func cached() -> [String: GameEventsSnapshot] { [:] }
    func loadCached() async -> [String: GameEventsSnapshot] { [:] }
    func refresh() async -> [String: GameEventsSnapshot] { [:] }
}
