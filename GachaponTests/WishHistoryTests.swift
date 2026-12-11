// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
import LauncherCore
@testable import Gachapon

@Test func wishHistoryFindsTheNewestCachedLink() throws {
    let text = "junk\u{0}https://gs.hoyoverse.com/genshin/event/e20190909gacha-v3/index.html?authkey_ver=1&authkey=OLD&game_biz=hk4e_global\u{0}"
        + "https://example.com/page?authkey=NOTGACHA\u{0}"
        + "https://gs.hoyoverse.com/genshin/event/e20190909gacha-v3/index.html?authkey_ver=1&sign_type=2&authkey=NEW%2Bkey&lang=en&game_biz=hk4e_global&region=os_asia\u{0}tail"
    let link = try #require(WishHistory.latestLink(in: text))
    #expect(URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "authkey" }?.value == "NEW+key")
    #expect(WishHistory.latestLink(in: "nothing here") == nil)
}

@Test func wishHistoryRequestKeepsOnlyAuthenticationFields() throws {
    let link = try #require(URL(string: "https://gs.hoyoverse.com/x/index.html?authkey=K&authkey_ver=1&sign_type=2&game_biz=hk4e_global&region=os_asia&uid=12345&extra=1"))
    let url = try #require(WishHistory.request(link: link, family: .genshin, region: .global, banner: "301", endID: "0"))
    let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
    #expect(url.host == "public-operation-hk4e-sg.hoyoverse.com")
    #expect(Set(items.map(\.name)) == ["authkey", "authkey_ver", "sign_type", "game_biz", "region", "lang", "gacha_type", "size", "end_id"])
    let zzz = try #require(WishHistory.request(link: link, family: .zzz, region: .mainlandChina, banner: "2", endID: "9"))
    #expect(zzz.host == "public-operation-nap.mihoyo.com")
    #expect(URLComponents(url: zzz, resolvingAgainstBaseURL: false)?.queryItems?.contains { $0.name == "real_gacha_type" && $0.value == "2" } == true)
}

@Test func wishHistoryParsesPagesAndExpiredKeys() throws {
    let page = Data(#"{"retcode":0,"message":"OK","data":{"list":[{"id":"2","name":"Furina","item_type":"Character","rank_type":"5","time":"2026-12-01 10:00:00"},{"id":"1","name":"Slingshot","item_type":"Weapon","rank_type":"3","time":"2026-12-01 09:59:00"}]}}"#.utf8)
    let pulls = try WishHistory.parse(page, banner: "301")
    #expect(pulls.map(\.id) == ["2", "1"] && pulls[0].rank == 5 && pulls[0].banner == "301")
    #expect(throws: WishHistory.Failure.expired) { try WishHistory.parse(Data(#"{"retcode":-101,"message":"authkey timeout"}"#.utf8), banner: "301") }
    // Signal Search reports an expired key with retcode -1.
    #expect(throws: WishHistory.Failure.expired) { try WishHistory.parse(Data(#"{"retcode":-1,"message":"auth key time out","data":null}"#.utf8), banner: "1") }
}

@Test func wishHistoryCountsPity() {
    func pull(_ id: Int, _ rank: Int) -> WishHistory.Pull { .init(id: String(id), name: "\(id)", itemType: "", rank: rank, time: "", banner: "301") }
    // Newest first: 2 pulls since the last 5-star (#5), which took 3; #2 took 2.
    let newestFirst = [pull(7, 3), pull(6, 4), pull(5, 5), pull(4, 3), pull(3, 3), pull(2, 5), pull(1, 3)]
    let result = WishHistory.pity(newestFirst)
    #expect(result.current == 2)
    #expect(result.fiveStars.map(\.pull.id) == ["5", "2"] && result.fiveStars.map(\.pity) == [3, 2])
}
