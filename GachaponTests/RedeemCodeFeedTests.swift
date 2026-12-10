// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
@testable import Gachapon

@Suite @MainActor struct RedeemCodeFeedTests {
    private let page = """
        <article class="code-card" data-code="OMEGA" data-code-group="general" data-expires-at="" data-state="active"><h3><code>OMEGA</code></h3></article>
        <article class="code-card" data-code="OLDONE" data-state="expired"></article>
        <article class="code-card" data-code="bad code!" data-state="active"></article>
        <article class="code-card" data-code="OMEGA" data-state="active"></article>
        <article class="code-card" data-code="FRESH" data-state="active"><h3><code>FRESH</code></h3><span class="code-added">Added <time dateTime="2026-12-08">8 Dec 2026</time></span></article>
        <article class="code-card" data-code="OLDER" data-state="active"><span class="code-added">Added <time dateTime="2026-11-01">1 Nov 2026</time></span></article>
        """
    private let now = ISO8601DateFormatter().date(from: "2026-12-10T12:00:00Z")!

    @Test func parsesActiveCodesNewestFirstWithDates() {
        let codes = RedeemCodeFeed.activeCodes(in: page)
        #expect(codes.map(\.code) == ["FRESH", "OLDER", "OMEGA"])
        #expect(codes[0].added == ISO8601DateFormatter().date(from: "2026-12-08T00:00:00Z"))
        #expect(codes[2].added == nil)
    }

    @Test func newMeansRecentAndUnopenedAndRefreshIsThrottled() async throws {
        let name = "gachapon.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let html = Data(page.utf8), now = now
        let feed = RedeemCodeFeed(defaults: defaults, now: { now }, fetch: { _ in html })
        await feed.refresh()
        let codes = try #require(feed.codes[.starrail])
        #expect(codes.map { feed.isNew($0) } == [true, false, true])
        feed.markSeen("FRESH")
        #expect(feed.newCount(.starrail) == 1)
        let reloaded = RedeemCodeFeed(defaults: defaults, now: { now }, fetch: { _ in Data() })
        await reloaded.refresh()
        #expect(reloaded.codes[.zzz]?.map(\.code) == ["FRESH", "OLDER", "OMEGA"] && !reloaded.isNew(codes[0]))
    }
}
