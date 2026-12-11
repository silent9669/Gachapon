// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore

/// Wish / Warp / Signal history from HoYoverse's official gacha log API. The game caches a
/// history link (with a temporary authkey) after the player opens the history screen in
/// game; Gachapon reads that link from the game's own web cache and never logs it.
enum WishHistory {
    struct Banner: Identifiable, Hashable, Sendable {
        let id: String
        let name: LocalizedStringResource
        static func == (a: Self, b: Self) -> Bool { a.id == b.id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    struct Pull: Codable, Identifiable, Hashable, Sendable {
        let id: String
        let name: String
        let itemType: String
        let rank: Int
        let time: String
        let banner: String
    }

    enum Failure: Error, Equatable { case noLink, expired, server(String) }

    static func banners(_ family: GameFamily) -> [Banner] {
        switch family {
        case .genshin: [.init(id: "301", name: "Character Event"), .init(id: "302", name: "Weapon Event"),
            .init(id: "500", name: "Chronicled"), .init(id: "200", name: "Standard")]
        case .starrail: [.init(id: "11", name: "Character Event"), .init(id: "12", name: "Light Cone Event"),
            .init(id: "1", name: "Standard")]
        case .zzz: [.init(id: "2", name: "Exclusive Channel"), .init(id: "3", name: "W-Engine Channel"),
            .init(id: "1", name: "Standard"), .init(id: "5", name: "Bangboo")]
        default: []
        }
    }

    /// The newest history link the game cached, or nil when the player hasn't opened history yet.
    static func cachedLink(installPath: URL, definition: GameDefinition) -> URL? {
        let caches = installPath.appendingPathComponent(definition.dataDirectoryName).appendingPathComponent("webCaches")
        let versions = ((try? FileManager.default.contentsOfDirectory(at: caches, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
            .sorted { modified($0) > modified($1) }
        for version in versions {
            let file = version.appendingPathComponent("Cache/Cache_Data/data_2")
            guard let data = try? Data(contentsOf: file) else { continue }
            if let link = latestLink(in: String(decoding: data, as: UTF8.self)) { return link }
        }
        return nil
    }

    /// Last cached URL that carries an authkey for a gacha log or history page.
    static func latestLink(in text: String) -> URL? {
        let pattern = #"https://[A-Za-z0-9.\-]+/[^\s\x{00}"']*?authkey=[^\s\x{00}"'&]+(?:&[^\s\x{00}"']*)?"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        for match in regex.matches(in: text, range: range).reversed() {
            guard let r = Range(match.range, in: text) else { continue }
            let candidate = String(text[r])
            guard candidate.contains("gacha") || candidate.contains("getGachaLog") else { continue }
            if let url = URL(string: candidate), URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.contains(where: { $0.name == "authkey" && !($0.value ?? "").isEmpty }) == true {
                return url
            }
        }
        return nil
    }

    static func endpoint(_ family: GameFamily, region: Region) -> URL? {
        let cn = region == .mainlandChina
        return switch family {
        case .genshin: URL(string: cn ? "https://public-operation-hk4e.mihoyo.com/gacha_info/api/getGachaLog"
            : "https://public-operation-hk4e-sg.hoyoverse.com/gacha_info/api/getGachaLog")
        case .starrail: URL(string: cn ? "https://public-operation-hkrpg.mihoyo.com/common/gacha_record/api/getGachaLog"
            : "https://public-operation-hkrpg-sg.hoyoverse.com/common/gacha_record/api/getGachaLog")
        case .zzz: URL(string: cn ? "https://public-operation-nap.mihoyo.com/common/gacha_record/api/getGachaLog"
            : "https://public-operation-nap-sg.hoyoverse.com/common/gacha_record/api/getGachaLog")
        default: nil
        }
    }

    /// The API request for one page: only the cached link's authentication fields are carried over.
    static func request(link: URL, family: GameFamily, region: Region, banner: String, endID: String) -> URL? {
        guard let endpoint = endpoint(family, region: region),
              let cached = URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        let kept: Set<String> = ["authkey", "authkey_ver", "sign_type", "lang", "game_biz", "region", "auth_appid"]
        var items = cached.filter { kept.contains($0.name) }
        if !items.contains(where: { $0.name == "lang" }) { items.append(.init(name: "lang", value: "en")) }
        items.append(.init(name: family == .zzz ? "real_gacha_type" : "gacha_type", value: banner))
        items += [.init(name: "size", value: "20"), .init(name: "end_id", value: endID)]
        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)
        components?.queryItems = items
        return components?.url
    }

    static func parse(_ data: Data, banner: String) throws -> [Pull] {
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw Failure.server("") }
        let code = object["retcode"] as? Int ?? -1
        let message = (object["message"] as? String ?? "").lowercased()
        if code == -101 || code == -100 || (message.contains("auth") && message.contains("time")) { throw Failure.expired }
        guard code == 0, let list = (object["data"] as? [String: Any])?["list"] as? [[String: Any]] else {
            throw Failure.server(object["message"] as? String ?? "")
        }
        return list.compactMap { item in
            guard let id = item["id"] as? String, let name = item["name"] as? String else { return nil }
            return Pull(id: id, name: name, itemType: item["item_type"] as? String ?? "",
                rank: Int(item["rank_type"] as? String ?? "") ?? 3, time: item["time"] as? String ?? "", banner: banner)
        }
    }

    /// Pages newest to oldest until a known pull or the end. Returns newest-first pulls.
    static func fetch(link: URL, family: GameFamily, region: Region, banner: String, known: Set<String>,
        session: URLSession = .shared) async throws -> [Pull] {
        var result: [Pull] = [], endID = "0"
        for _ in 0..<500 {
            guard let url = request(link: link, family: family, region: region, banner: banner, endID: endID) else { throw Failure.noLink }
            let (data, _) = try await session.data(from: url)
            let page = try parse(data, banner: banner)
            let fresh = page.prefix { !known.contains($0.id) }
            result += fresh
            guard fresh.count == page.count, page.count == 20, let last = page.last else { break }
            endID = last.id
            try await Task.sleep(for: .milliseconds(300))
        }
        return result
    }

    /// Pulls since the last 5-star, and each 5-star with the pity it took (oldest first input).
    static func pity(_ newestFirst: [Pull]) -> (current: Int, fiveStars: [(pull: Pull, pity: Int)]) {
        var count = 0, stars: [(Pull, Int)] = []
        for pull in newestFirst.reversed() {
            count += 1
            if pull.rank == 5 { stars.append((pull, count)); count = 0 }
        }
        return (count, stars.reversed())
    }

    private static func modified(_ url: URL) -> Date {
        ((try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate) ?? .distantPast
    }
}

/// Saved history per game, merged by pull ID so later fetches only need new pages.
struct WishHistoryStore: Sendable {
    let folder: URL

    func load(_ gameID: String) -> [WishHistory.Pull] {
        guard let data = try? Data(contentsOf: file(gameID)) else { return [] }
        return (try? JSONDecoder().decode([WishHistory.Pull].self, from: data)) ?? []
    }

    func save(_ pulls: [WishHistory.Pull], for gameID: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(pulls).write(to: file(gameID), options: .atomic)
    }

    private func file(_ gameID: String) -> URL { folder.appendingPathComponent("\(gameID).json") }
}
