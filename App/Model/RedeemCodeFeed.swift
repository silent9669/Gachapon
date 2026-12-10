// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import LauncherCore

/// Active redemption codes per Global game, read from Prydwen's public codes pages at most
/// every six hours. Codes the user hasn't opened yet count as new.
@MainActor @Observable final class RedeemCodeFeed {
    static let pages: [GameFamily: String] = [.genshin: "genshin-impact", .starrail: "star-rail", .zzz: "zenless"]
    static let refreshInterval: TimeInterval = 6 * 3600
    private let defaults: UserDefaults
    private let fetch: @Sendable (URL) async throws -> Data
    private let now: () -> Date
    private(set) var codes: [GameFamily: [String]]
    private(set) var seen: Set<String>

    init(defaults: UserDefaults, now: @escaping () -> Date = Date.init,
         fetch: @escaping @Sendable (URL) async throws -> Data = RedeemCodeFeed.download) {
        self.defaults = defaults; self.fetch = fetch; self.now = now
        let stored = defaults.dictionary(forKey: "redeemCodes") as? [String: [String]] ?? [:]
        codes = Dictionary(uniqueKeysWithValues: stored.compactMap { key, value in GameFamily(rawValue: key).map { ($0, value) } })
        seen = Set(defaults.stringArray(forKey: "seenRedeemCodes") ?? [])
    }

    func isNew(_ code: String) -> Bool { !seen.contains(code) }

    func markSeen(_ code: String) {
        seen.insert(code)
        defaults.set(Array(seen).sorted(), forKey: "seenRedeemCodes")
    }

    /// Fetches every page when the last refresh is older than six hours (or `force`). Failures keep the cache.
    func refresh(force: Bool = false) async {
        let last = defaults.object(forKey: "redeemCodesFetched") as? Date ?? .distantPast
        guard force || now().timeIntervalSince(last) >= Self.refreshInterval else { return }
        var updated = codes
        for (family, slug) in Self.pages {
            guard let url = URL(string: "https://www.prydwen.gg/\(slug)/codes"),
                  let data = try? await fetch(url) else { continue }
            let parsed = Self.activeCodes(in: String(decoding: data, as: UTF8.self))
            if !parsed.isEmpty { updated[family] = parsed }
        }
        codes = updated
        defaults.set(Dictionary(uniqueKeysWithValues: updated.map { ($0.key.rawValue, $0.value) }), forKey: "redeemCodes")
        defaults.set(now(), forKey: "redeemCodesFetched")
    }

    /// `<article class="code-card" … data-code="X" … data-state="active">`, in page order, deduplicated.
    nonisolated static func activeCodes(in html: String) -> [String] {
        var result: [String] = []
        for match in html.matches(of: /<article class="code-card"[^>]*>/) {
            let tag = String(match.output)
            guard tag.contains(#"data-state="active""#),
                  let code = tag.firstMatch(of: /data-code="([A-Za-z0-9]{4,24})"/)?.output.1 else { continue }
            let value = String(code)
            if !result.contains(value) { result.append(value) }
        }
        return result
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
