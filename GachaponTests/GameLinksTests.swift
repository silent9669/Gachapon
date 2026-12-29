// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore
import Testing
@testable import Gachapon

@Suite struct GameLinksTests {
    @Test func globalOnlyAndCodesAreSanitized() throws {
        let genshin = try #require(GameDefinition.find("genshin")), cn = try #require(GameDefinition.find("genshin-cn"))
        #expect(GameLinks.checkIn(cn) == nil && GameLinks.redeem(cn) == nil)
        #expect(GameLinks.redeem(genshin, code: " genshingift ")?.absoluteString == "https://genshin.hoyoverse.com/en/gift?code=GENSHINGIFT")
        #expect(GameLinks.redeem(genshin, code: "not a code; rm")?.absoluteString == "https://genshin.hoyoverse.com/en/gift")
        #expect(GameLinks.checkIn(try #require(GameDefinition.find("petitplanet"))) == nil)
        #expect(GameLinks.screenshotFolder(try #require(GameDefinition.find("zzz"))) == "ScreenShot")
    }

    @Test(arguments: [("genshin", "index.html#/ys"), ("honkai", "index.html#/bh3"), ("starrail", "rpg/index.html#/hsr"),
        ("zzz", "zzz-game-record/index.html#/zzz")])
    func recordsOpenTheGamesOwnPage(id: String, ending: String) throws {
        #expect(GameLinks.records(try #require(GameDefinition.find(id)))?.absoluteString.hasSuffix(ending) == true)
        #expect(GameLinks.records(try #require(GameDefinition.find(id + "-cn"))) == nil)
    }
}
