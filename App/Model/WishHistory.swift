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
        /// Pulls that guarantee the top rank.
        let hardPity: Int
        /// Beginner, collaboration and rerun banners: shown only once they hold pulls, and a
        /// failure to read one doesn't stop the others.
        var optional = false
        static func == (a: Self, b: Self) -> Bool { a.id == b.id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    struct Pull: Codable, Identifiable, Hashable, Sendable {
        let id: String
        let name: String
        let itemType: String
        /// The API's `rank_type`: 3–5 in Genshin and Star Rail, 2–4 (B/A/S) in Zenless Zone Zero.
        let rank: Int
        let time: String
        let banner: String
        /// The account; absent in history saved before accounts were kept apart.
        var uid: String? = nil
    }

    enum Failure: Error, Equatable { case noLink, expired, rateLimited, server(String) }

    static func banners(_ family: GameFamily) -> [Banner] {
        switch family {
        case .genshin: [.init(id: "301", name: "Character Event", hardPity: 90), .init(id: "302", name: "Weapon Event", hardPity: 80),
            .init(id: "500", name: "Chronicled", hardPity: 90), .init(id: "200", name: "Standard", hardPity: 90),
            .init(id: "100", name: "Beginners'", hardPity: 20, optional: true)]
        case .starrail: [.init(id: "11", name: "Character Event", hardPity: 90), .init(id: "12", name: "Light Cone Event", hardPity: 80),
            .init(id: "1", name: "Standard", hardPity: 90), .init(id: "21", name: "Character Collab", hardPity: 90, optional: true),
            .init(id: "22", name: "Light Cone Collab", hardPity: 80, optional: true), .init(id: "2", name: "Departure", hardPity: 50, optional: true)]
        case .zzz: [.init(id: "2", name: "Exclusive Channel", hardPity: 90), .init(id: "3", name: "W-Engine Channel", hardPity: 80),
            .init(id: "1", name: "Standard", hardPity: 90), .init(id: "5", name: "Bangboo", hardPity: 80),
            .init(id: "102", name: "Exclusive Rescreening", hardPity: 90, optional: true),
            .init(id: "103", name: "W-Engine Reverberation", hardPity: 80, optional: true)]
        default: []
        }
    }

    /// Zenless Zone Zero's rerun channels and the ordinary channel each one reruns.
    static func rerunBase(_ family: GameFamily, banner: String) -> String? {
        guard family == .zzz else { return nil }
        return ["102": "2", "103": "3"][banner]
    }

    /// 5 for the top rank, 4 for the next, on every game's scale.
    static func stars(_ pull: Pull, family: GameFamily) -> Int { family == .zzz ? pull.rank + 1 : pull.rank }

    /// History links the game cached, newest first, or none when the player hasn't opened history yet.
    static func cachedLinks(installPath: URL, definition: GameDefinition) -> [URL] {
        let caches = installPath.appendingPathComponent(definition.dataDirectoryName).appendingPathComponent("webCaches")
        let files = ((try? FileManager.default.contentsOfDirectory(at: caches, includingPropertiesForKeys: nil)) ?? [])
            .map { $0.appendingPathComponent("Cache/Cache_Data/data_2") }
            .sorted { modified($0) > modified($1) }
        for file in files {
            guard let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { continue }
            let links = latestLinks(in: String(decoding: data, as: UTF8.self), biz: definition.biz)
            if !links.isEmpty { return links }
        }
        return []
    }

    /// Cached history URLs with an authkey for this game edition, newest first and one per authkey.
    static func latestLinks(in text: String, biz: String) -> [URL] {
        guard let regex = try? NSRegularExpression(pattern: #"https://[\x21-\x7e]+"#) else { return [] }
        var keys: Set<String> = [], links: [URL] = []
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            guard let r = Range(match.range, in: text), let url = URL(string: String(text[r])),
                  let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
                  let key = items.first(where: { $0.name == "authkey" })?.value, !key.isEmpty,
                  // Event pages carry authkeys too, but only a history page's key reads history.
                  items.contains(where: { $0.name == "auth_appid" && $0.value == "webview_gacha" }) || url.path.contains("gacha"),
                  items.first(where: { $0.name == "game_biz" })?.value.map({ $0 == biz }) ?? true,
                  keys.insert(key).inserted else { continue }
            links.append(url)
        }
        return links
    }

    static func endpoint(_ family: GameFamily, region: Region, banner: String = "") -> URL? {
        let cn = region == .mainlandChina
        return switch family {
        case .genshin: URL(string: cn ? "https://public-operation-hk4e.mihoyo.com/gacha_info/api/getGachaLog"
            : "https://public-operation-hk4e-sg.hoyoverse.com/gacha_info/api/getGachaLog")
        case .starrail:
            // Collaboration warps answer only on their own endpoint; the usual one returns an empty list.
            URL(string: (cn ? "https://public-operation-hkrpg.mihoyo.com" : "https://public-operation-hkrpg-sg.hoyoverse.com")
                + (["21", "22"].contains(banner) ? "/common/gacha_record/api/getLdGachaLog" : "/common/gacha_record/api/getGachaLog"))
        case .zzz: URL(string: cn ? "https://public-operation-nap.mihoyo.com/common/gacha_record/api/getGachaLog"
            : "https://public-operation-nap-sg.hoyoverse.com/common/gacha_record/api/getGachaLog")
        default: nil
        }
    }

    /// The API request for one page: only the cached link's authentication fields are carried over.
    static func request(link: URL, family: GameFamily, region: Region, banner: String, page: Int = 1, endID: String) -> URL? {
        guard let endpoint = endpoint(family, region: region, banner: banner),
              let cached = URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        let value = { (name: String) in cached.first { $0.name == name }?.value }
        var items: [URLQueryItem] = [.init(name: "authkey_ver", value: value("authkey_ver") ?? "1"),
            .init(name: "sign_type", value: value("sign_type") ?? "2"), .init(name: "auth_appid", value: value("auth_appid") ?? "webview_gacha"),
            .init(name: "lang", value: value("lang") ?? "en")]
        items += ["region", "game_biz"].compactMap { name in value(name).map { URLQueryItem(name: name, value: $0) } }
        items.append(.init(name: "authkey", value: value("authkey")))
        if let base = rerunBase(family, banner: banner) {
            // Reruns are asked for the way the game's own page does; adding the ordinary channel's
            // internal type makes the server ignore the request.
            items += [.init(name: "real_gacha_type", value: banner), .init(name: "init_log_gacha_base_type", value: value("init_log_gacha_base_type") ?? base)]
        } else if family == .zzz {
            // Signal Search returns an empty list unless the internal channel type comes with the real one.
            let channel = "\(banner)001"
            items += [.init(name: "gacha_type", value: channel), .init(name: "real_gacha_type", value: banner),
                .init(name: "init_log_gacha_type", value: channel), .init(name: "init_log_gacha_base_type", value: banner)]
        } else {
            items.append(.init(name: "gacha_type", value: banner))
        }
        items += [.init(name: "page", value: String(page)), .init(name: "size", value: "20"), .init(name: "end_id", value: endID)]
        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)
        components?.queryItems = items
        // `URLComponents` leaves a plus sign as it is and servers read it as a space, which breaks the authkey.
        let query = components?.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        components?.percentEncodedQuery = query
        return components?.url
    }

    static func parse(_ data: Data, banner: String) throws -> [Pull] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw Failure.server("") }
        let code = object["retcode"] as? Int ?? -1
        let message = object["message"] as? String ?? ""
        // Servers word an expired key differently ("authkey timeout", "auth key time out").
        if code == -100 || code == -101 || message.lowercased().filter(\.isLetter).contains("authkey") { throw Failure.expired }
        if code == -110 { throw Failure.rateLimited }
        guard code == 0, let list = (object["data"] as? [String: Any])?["list"] as? [[String: Any]] else { throw Failure.server(message) }
        return list.compactMap { item in
            guard let id = item["id"] as? String, !id.isEmpty, let name = item["name"] as? String,
                  let rank = Int(item["rank_type"] as? String ?? "") else { return nil }
            return Pull(id: id, name: name, itemType: item["item_type"] as? String ?? "", rank: rank,
                time: item["time"] as? String ?? "", banner: banner, uid: item["uid"] as? String)
        }
    }

    /// Pages newest to oldest until a known pull or the end. Returns newest-first pulls.
    static func fetch(link: URL, family: GameFamily, region: Region, banner: String, known: Set<String>,
        session: URLSession = .shared, pause: Duration = .milliseconds(300)) async throws -> [Pull] {
        var result: [Pull] = [], endID = "0"
        for page in 1...5000 {
            guard let url = request(link: link, family: family, region: region, banner: banner, page: page, endID: endID) else { throw Failure.noLink }
            let list = try await readPage(url, banner: banner, session: session, pause: pause)
            let fresh = list.prefix { !known.contains($0.id) }
            result += fresh
            guard fresh.count == list.count, list.count == 20, let last = list.last, last.id != endID else { break }
            endID = last.id
            try await Task.sleep(for: pause)
        }
        return result
    }

    /// One page, retried twice when HoYoverse asks to slow down or has a server problem.
    private static func readPage(_ url: URL, banner: String, session: URLSession, pause: Duration) async throws -> [Pull] {
        for attempt in 0...2 {
            let (data, response) = try await session.data(from: url)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 200
            do {
                if status == 429 { throw Failure.rateLimited }
                if status >= 500 { throw Failure.server("") }
                return try parse(data, banner: banner)
            } catch let failure as Failure where attempt < 2 && (failure == .rateLimited || failure == .server("")) {
                try await Task.sleep(for: pause * 8 * (attempt + 1))
            }
        }
        throw Failure.rateLimited
    }

    struct Pity: Equatable {
        /// Pulls since the last top-rank and since the last pull of the next rank or better.
        var current = 0, currentFour = 0
        /// Each top-rank pull, newest first, with the pulls it took.
        var fiveStars: [(pull: Pull, pity: Int)] = []
        /// The pity count of every 4- and 5-star pull, by pull ID.
        var counts: [String: Int] = [:]

        var average: Double? { fiveStars.isEmpty ? nil : Double(fiveStars.map(\.pity).reduce(0, +)) / Double(fiveStars.count) }

        static func == (a: Self, b: Self) -> Bool {
            a.current == b.current && a.currentFour == b.currentFour && a.counts == b.counts
                && a.fiveStars.map(\.pull.id) == b.fiveStars.map(\.pull.id)
        }
    }

    /// Pity for one banner's newest-first pulls.
    static func pity(_ newestFirst: [Pull], family: GameFamily) -> Pity {
        var result = Pity()
        for pull in newestFirst.reversed() {
            result.current += 1; result.currentFour += 1
            switch stars(pull, family: family) {
            case 5:
                result.fiveStars.insert((pull, result.current), at: 0)
                result.counts[pull.id] = result.current
                result.current = 0
                // A top-rank pull also resets the next rank's counter.
                result.currentFour = 0
            case 4:
                result.counts[pull.id] = result.currentFour
                result.currentFour = 0
            default: break
            }
        }
        return result
    }

    /// Adds freshly read pulls for one account: drops reruns the server answered with the ordinary
    /// channel's records, assigns the account to history saved before accounts were kept apart and
    /// returns everything newest first.
    static func merge(_ fresh: [Pull], into saved: [Pull], family: GameFamily) -> [Pull] {
        let ordinary = Set(fresh.filter { rerunBase(family, banner: $0.banner) == nil }.map(\.id))
            .union(saved.filter { rerunBase(family, banner: $0.banner) == nil }.map(\.id))
        let unseparable = Set(fresh.filter { rerunBase(family, banner: $0.banner) != nil && ordinary.contains($0.id) }.map(\.banner))
        let fresh = fresh.filter { !unseparable.contains($0.banner) }
        let uids = Set(saved.compactMap(\.uid))
        let uid = fresh.first?.uid
        var byID: [String: Pull] = [:]
        for var pull in saved {
            if pull.uid == nil, uids.isEmpty, uid != nil { pull.uid = uid }
            byID[pull.id] = pull
        }
        for pull in fresh where pull.uid == uid { byID[pull.id] = pull }
        return byID.values.sorted { ($0.id.count, $0.id) > ($1.id.count, $1.id) }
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
