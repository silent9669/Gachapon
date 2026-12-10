// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore

/// One active code and the day Prydwen says it was added, when it says.
struct RedeemCode: Codable, Equatable, Hashable, Sendable {
    let code: String
    var added: Date?
}

/// Active redemption codes per Global game, read from Prydwen's public codes pages at most
/// every six hours. Codes the user hasn't opened yet count as new.
@MainActor @Observable final class RedeemCodeFeed {
    static let pages: [GameFamily: String] = [.genshin: "genshin-impact", .starrail: "star-rail", .zzz: "zenless"]
    static let refreshInterval: TimeInterval = 6 * 3600
    private let defaults: UserDefaults
    private let fetch: @Sendable (URL) async throws -> Data
    private let now: () -> Date
    private(set) var codes: [GameFamily: [RedeemCode]]
    private(set) var seen: Set<String>

    init(defaults: UserDefaults, now: @escaping () -> Date = Date.init,
         fetch: @escaping @Sendable (URL) async throws -> Data = RedeemCodeFeed.download) {
        self.defaults = defaults; self.fetch = fetch; self.now = now
        let stored = defaults.data(forKey: "redeemCodesV2").flatMap { try? JSONDecoder().decode([String: [RedeemCode]].self, from: $0) } ?? [:]
        codes = Dictionary(uniqueKeysWithValues: stored.compactMap { key, value in GameFamily(rawValue: key).map { ($0, value) } })
        seen = Set(defaults.stringArray(forKey: "seenRedeemCodes") ?? [])
    }

    /// Added in the last seven days (or undated) and not opened yet.
    func isNew(_ code: RedeemCode) -> Bool {
        guard !seen.contains(code.code) else { return false }
        return code.added.map { now().timeIntervalSince($0) < 7 * 86_400 } ?? true
    }

    func newCount(_ family: GameFamily) -> Int { (codes[family] ?? []).filter(isNew).count }

    func markSeen(_ code: String) {
        seen.insert(code)
        defaults.set(Array(seen).sorted(), forKey: "seenRedeemCodes")
    }

    /// Fetches every page when the last refresh is older than six hours (or `force`). Failures keep the cache.
    func refresh(force: Bool = false) async {
        let last = defaults.object(forKey: "redeemCodesFetchedV2") as? Date ?? .distantPast
        guard force || now().timeIntervalSince(last) >= Self.refreshInterval else { return }
        var updated = codes
        for (family, slug) in Self.pages {
            guard let url = URL(string: "https://www.prydwen.gg/\(slug)/codes"),
                  let data = try? await fetch(url) else { continue }
            let parsed = Self.activeCodes(in: String(decoding: data, as: UTF8.self))
            if !parsed.isEmpty { updated[family] = parsed }
        }
        codes = updated
        if let data = try? JSONEncoder().encode(Dictionary(uniqueKeysWithValues: updated.map { ($0.key.rawValue, $0.value) })) {
            defaults.set(data, forKey: "redeemCodesV2")
        }
        defaults.set(now(), forKey: "redeemCodesFetchedV2")
    }

    /// Each `<article class="code-card" … data-code="X" … data-state="active">` with the card's
    /// `Added <time dateTime="YYYY-MM-DD">`, newest first (undated last), deduplicated.
    nonisolated static func activeCodes(in html: String) -> [RedeemCode] {
        let day = DateFormatter()
        day.locale = Locale(identifier: "en_US_POSIX"); day.timeZone = TimeZone(identifier: "UTC"); day.dateFormat = "yyyy-MM-dd"
        var result: [RedeemCode] = []
        for card in html.components(separatedBy: #"<article class="code-card""#).dropFirst() {
            guard let tagEnd = card.firstIndex(of: ">") else { continue }
            let tag = card[..<tagEnd]
            guard tag.contains(#"data-state="active""#),
                  let code = tag.firstMatch(of: /data-code="([A-Za-z0-9]{4,24})"/)?.output.1 else { continue }
            let body = String(card[tagEnd...]).components(separatedBy: "</article>").first ?? ""
            let added = body.firstMatch(of: /code-added[^<]*<time dateTime="(\d{4}-\d{2}-\d{2})"/).flatMap { day.date(from: String($0.output.1)) }
            if !result.contains(where: { $0.code == code }) { result.append(RedeemCode(code: String(code), added: added)) }
        }
        return result.enumerated().sorted { lhs, rhs in
            switch (lhs.element.added, rhs.element.added) {
            case let (l?, r?) where l != r: l > r
            case (.some, nil): true
            case (nil, .some): false
            default: lhs.offset < rhs.offset
            }
        }.map(\.element)
    }

    nonisolated static func download(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15",
            forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, data.count < 4_000_000 else { throw URLError(.badServerResponse) }
        return data
    }
}
