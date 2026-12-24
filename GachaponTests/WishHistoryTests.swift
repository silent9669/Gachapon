// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
import LauncherCore
@testable import Gachapon

private func query(_ url: URL) -> [String: String] {
    Dictionary((URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { ($0.name, $0.value ?? "") }) { a, _ in a }
}

@Test func wishHistoryFindsTheNewestCachedLinkForThisEdition() throws {
    let text = "junk\u{0}1/0/https://gs.hoyoverse.com/genshin/event/e20190909gacha-v3/index.html?authkey_ver=1&authkey=OLD&game_biz=hk4e_global\u{0}\u{1}"
        + "https://act.hoyoverse.com/event/index.html?authkey=EVENT&auth_appid=e20261120invite&game_biz=hk4e_global\u{0}"
        + "https://gs.hoyoverse.com/genshin/event/e20190909gacha-v3/index.html?authkey=CN&game_biz=hk4e_cn\u{0}"
        + "https://gs.hoyoverse.com/genshin/event/e20190909gacha-v3/index.html?authkey_ver=1&sign_type=2&authkey=NEW%2Bkey&lang=en&game_biz=hk4e_global&region=os_asia#/log\u{0}\u{FFFD}tail"
    let links = WishHistory.latestLinks(in: text, biz: "hk4e_global")
    #expect(links.map { query($0)["authkey"] } == ["NEW+key", "OLD"])
    #expect(query(links[0])["region"] == "os_asia")
    #expect(WishHistory.latestLinks(in: "nothing here", biz: "hk4e_global").isEmpty)
}

@Test func wishHistoryRequestKeepsOnlyAuthenticationFields() throws {
    let link = try #require(URL(string: "https://gs.hoyoverse.com/x/index.html?authkey=K&authkey_ver=1&sign_type=2&game_biz=hk4e_global&region=os_asia&uid=12345&extra=1"))
    let url = try #require(WishHistory.request(link: link, family: .genshin, region: .global, banner: "301", endID: "0"))
    #expect(url.host == "public-operation-hk4e-sg.hoyoverse.com")
    #expect(Set(query(url).keys) == ["authkey", "authkey_ver", "sign_type", "auth_appid", "game_biz", "region", "lang", "gacha_type", "page", "size", "end_id"])
    #expect(query(url)["gacha_type"] == "301")
}

/// HoYoverse refused keys with a plus sign: "illegal base64 data at input byte 39".
@Test func aPlusSignInTheKeyStaysAPlusSign() throws {
    let link = try #require(URL(string: "https://gs.hoyoverse.com/nap/event/e20230424gacha-v3/index.html?authkey=a%2Bb%2Fc%3D&game_biz=nap_global"))
    let url = try #require(WishHistory.request(link: link, family: .zzz, region: .global, banner: "2", endID: "0"))
    #expect(url.absoluteString.contains("authkey=a%2Bb/c%3D&") && query(url)["authkey"] == "a+b/c=")
}

@Test func signalSearchSendsTheInternalChannelWithTheRealOne() throws {
    let link = try #require(URL(string: "https://gs.hoyoverse.com/nap/event/e20230424gacha/index.html?authkey=K&game_biz=nap_cn&region=prod_gf_cn"))
    let zzz = try #require(WishHistory.request(link: link, family: .zzz, region: .mainlandChina, banner: "2", page: 3, endID: "9"))
    #expect(zzz.host == "public-operation-nap.mihoyo.com")
    let items = query(zzz)
    #expect(items["gacha_type"] == "2001" && items["real_gacha_type"] == "2" && items["init_log_gacha_type"] == "2001"
        && items["init_log_gacha_base_type"] == "2" && items["page"] == "3" && items["end_id"] == "9")
    // Reruns ask the way the game's own page does: no internal type.
    let rerun = query(try #require(WishHistory.request(link: link, family: .zzz, region: .mainlandChina, banner: "102", endID: "0")))
    #expect(rerun["real_gacha_type"] == "102" && rerun["init_log_gacha_base_type"] == "2" && rerun["gacha_type"] == nil)
}

@Test func starRailCollabWarpsUseTheirOwnEndpoint() throws {
    let link = try #require(URL(string: "https://gs.hoyoverse.com/hkrpg/event/e20211215gacha-v2/index.html?authkey=K&game_biz=hkrpg_global"))
    #expect(try #require(WishHistory.request(link: link, family: .starrail, region: .global, banner: "21", endID: "0")).path
        == "/common/gacha_record/api/getLdGachaLog")
    #expect(try #require(WishHistory.request(link: link, family: .starrail, region: .global, banner: "11", endID: "0")).path
        == "/common/gacha_record/api/getGachaLog")
}

@Test func wishHistoryParsesPagesExpiredKeysAndRateLimits() throws {
    let page = Data(#"{"retcode":0,"message":"OK","data":{"list":[{"uid":"800","id":"2","name":"Furina","item_type":"Character","rank_type":"5","time":"2026-12-01 10:00:00"},{"uid":"800","id":"1","name":"Slingshot","item_type":"Weapon","rank_type":"3","time":"2026-12-01 09:59:00"},{"id":"0","name":"Broken","rank_type":""}]}}"#.utf8)
    let pulls = try WishHistory.parse(page, banner: "301")
    #expect(pulls.map(\.id) == ["2", "1"] && pulls[0].rank == 5 && pulls[0].banner == "301" && pulls[0].uid == "800")
    #expect(throws: WishHistory.Failure.expired) { try WishHistory.parse(Data(#"{"retcode":-101,"message":"authkey timeout"}"#.utf8), banner: "301") }
    // Signal Search reports an expired key with retcode -1.
    #expect(throws: WishHistory.Failure.expired) { try WishHistory.parse(Data(#"{"retcode":-1,"message":"auth key time out","data":null}"#.utf8), banner: "1") }
    #expect(throws: WishHistory.Failure.rateLimited) { try WishHistory.parse(Data(#"{"retcode":-110,"message":"visit too frequently"}"#.utf8), banner: "1") }
}

private func pull(_ id: Int, _ rank: Int, banner: String = "301", uid: String? = "800") -> WishHistory.Pull {
    .init(id: String(id), name: "\(id)", itemType: "", rank: rank, time: "", banner: banner, uid: uid)
}

@Test func wishHistoryCountsPity() {
    // Newest first: 2 pulls since the last 5-star (#5), which took 3; #2 took 2.
    let newestFirst = [pull(7, 3), pull(6, 4), pull(5, 5), pull(4, 3), pull(3, 3), pull(2, 5), pull(1, 3)]
    let result = WishHistory.pity(newestFirst, family: .genshin)
    #expect(result.current == 2 && result.currentFour == 1)
    #expect(result.fiveStars.map(\.pull.id) == ["5", "2"] && result.fiveStars.map(\.pity) == [3, 2])
    #expect(result.counts == ["6": 1, "5": 3, "2": 2] && result.average == 2.5)
}

@Test func signalSearchSRanksResetPity() {
    // Zenless Zone Zero reports S as 4 and A as 3.
    let result = WishHistory.pity([pull(3, 2), pull(2, 4), pull(1, 3)], family: .zzz)
    #expect(result.current == 1 && result.fiveStars.map(\.pull.id) == ["2"] && result.counts["1"] == 1)
}

@Test func mergeKeepsAccountsApartAndDropsUnseparableReruns() {
    let legacy = [pull(1, 3, uid: nil)]
    let fresh = [pull(3, 3, banner: "2"), pull(2, 3, banner: "2")]
    let merged = WishHistory.merge(fresh, into: legacy, family: .zzz)
    #expect(merged.map(\.id) == ["3", "2", "1"] && merged.allSatisfy { $0.uid == "800" })
    // The server answered the rerun with the ordinary channel's records: the rerun isn't saved.
    let repeated = WishHistory.merge([pull(3, 3, banner: "102"), pull(4, 3, banner: "102")], into: merged, family: .zzz)
    #expect(repeated.map(\.id) == ["3", "2", "1"] && repeated.first?.banner == "2")
    // Another account's pulls don't take over history that already has an account.
    let other = WishHistory.merge([pull(10, 3, uid: "900")], into: merged, family: .zzz)
    #expect(other.map(\.id) == ["10", "3", "2", "1"] && other.filter { $0.uid == "800" }.count == 3)
}
