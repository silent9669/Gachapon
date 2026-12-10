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
        <article class="code-card" data-code="STARRAILGIFT" data-state="active"></article>
        """

    @Test func parsesActiveCodesOnly() {
        #expect(RedeemCodeFeed.activeCodes(in: page) == ["OMEGA", "STARRAILGIFT"])
    }

    @Test func refreshIsThrottledAndTracksNewCodes() async throws {
        let name = "gachapon.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let html = Data(page.utf8)
        let clock = Date(timeIntervalSince1970: 1_000_000)
        let feed = RedeemCodeFeed(defaults: defaults, now: { clock }, fetch: { _ in html })
        await feed.refresh()
        #expect(feed.codes[.starrail] == ["OMEGA", "STARRAILGIFT"])
        #expect(feed.isNew("OMEGA"))
        feed.markSeen("OMEGA")
        #expect(!feed.isNew("OMEGA") && feed.isNew("STARRAILGIFT"))
        let reloaded = RedeemCodeFeed(defaults: defaults, now: { clock }, fetch: { _ in Data() })
        #expect(reloaded.codes[.zzz] == ["OMEGA", "STARRAILGIFT"] && !reloaded.isNew("OMEGA"))
        await reloaded.refresh()
        #expect(reloaded.codes[.zzz] == ["OMEGA", "STARRAILGIFT"])
    }
}
