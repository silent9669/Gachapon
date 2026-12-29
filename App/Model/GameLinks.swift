// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore

/// Official HoYoverse pages for a Global edition: HoYoLAB daily check-in and code redemption,
/// plus the game's screenshot folder inside its install. Mainland China editions have none.
enum GameLinks {
    static func checkIn(_ game: GameDefinition) -> URL? {
        guard game.region == .global else { return nil }
        return switch game.family {
        case .genshin: URL(string: "https://act.hoyolab.com/ys/event/signin-sea-v3/index.html?act_id=e202102251931481")
        case .starrail: URL(string: "https://act.hoyolab.com/bbs/event/signin/hkrpg/index.html?act_id=e202303301540311")
        case .zzz: URL(string: "https://act.hoyolab.com/bbs/event/signin/zzz/e202406031448091.html?act_id=e202406031448091")
        case .honkaiImpact: URL(string: "https://act.hoyolab.com/bbs/event/signin-bh3/index.html?act_id=e202110291205111")
        case .petitPlanet: nil
        }
    }

    /// HoYoLAB's Battle Chronicle, where signed-in players see their records.
    static func records(_ game: GameDefinition) -> URL? {
        guard game.region == .global else { return nil }
        // Each game has its own page; without the route the first one always shows Genshin.
        return switch game.family {
        case .genshin: URL(string: "https://act.hoyolab.com/app/community-game-records-sea/index.html#/ys")
        case .honkaiImpact: URL(string: "https://act.hoyolab.com/app/community-game-records-sea/index.html#/bh3")
        case .starrail: URL(string: "https://act.hoyolab.com/app/community-game-records-sea/rpg/index.html#/hsr")
        case .zzz: URL(string: "https://act.hoyolab.com/app/zzz-game-record/index.html#/zzz")
        case .petitPlanet: nil
        }
    }

    static func redeem(_ game: GameDefinition, code: String? = nil) -> URL? {
        guard game.region == .global else { return nil }
        let base: String? = switch game.family {
        case .genshin: "https://genshin.hoyoverse.com/en/gift"
        case .starrail: "https://hsr.hoyoverse.com/gift"
        case .zzz: "https://zenless.hoyoverse.com/redemption"
        // Honkai Impact 3rd redeems codes only in the game.
        case .petitPlanet, .honkaiImpact: nil
        }
        guard let base, var components = URLComponents(string: base) else { return nil }
        let trimmed = code?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""
        if !trimmed.isEmpty, trimmed.allSatisfy({ $0.isLetter || $0.isNumber }) {
            components.queryItems = [URLQueryItem(name: "code", value: trimmed)]
        }
        return components.url
    }

    /// Relative screenshot folder from HoYoPlay's launch config (`game_screenshot_dir`).
    static func screenshotFolder(_ game: GameDefinition) -> String {
        switch game.family {
        case .genshin, .zzz, .honkaiImpact: "ScreenShot"
        case .starrail: "StarRail_Data/ScreenShots"
        case .petitPlanet: "PhotoAlbum"
        }
    }
}
