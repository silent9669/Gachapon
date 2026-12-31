// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation

/// What a graphics bundle contains, read from its catalog ID (`dxmt-wine11.22mg1.4-dxmt0.81`).
/// Catalog summaries leave out the Wine build and the patch number, so several versions read alike.
struct RuntimeBuild: Equatable {
    let graphics: String
    let patch: String?
    let wine: String
    let wineBuild: String?
    let isCrossOver: Bool

    init?(id: String) {
        guard let match = id.wholeMatch(of: /(?:dxmt|d3dmetal)-wine([\d.]+)(?:mg([\d.]+)|(cx))?-(?:dxmt|gptk)([\d.]+(?:b\d+)?)(?:-macgacha([\d.]+))?/) else { return nil }
        wine = String(match.1); wineBuild = match.2.map(String.init); isCrossOver = match.3 != nil
        graphics = String(match.4).replacing(/b(\d+)$/) { " beta \($0.1)" }
        patch = match.5.map(String.init)
    }

    var wineName: String {
        (isCrossOver ? "CrossOver Wine " : "Wine ") + wine + (wineBuild.map { " (\($0))" } ?? "")
    }

    /// Newest first: the graphics layer decides, then its patch, then Wine.
    static func isNewer(_ a: Self, _ b: Self) -> Bool {
        for (x, y) in [(a.graphics, b.graphics), (a.patch ?? "", b.patch ?? ""), (a.wine, b.wine), (a.wineBuild ?? "", b.wineBuild ?? "")] where x != y {
            return x.compare(y, options: .numeric) == .orderedDescending
        }
        return false
    }
}

extension RuntimeVersionGroup {
    /// Every version, newest first; versions without a readable build keep the catalog's order.
    var newestFirst: [AppModel.RuntimeRow] {
        rows.sorted { a, b in
            guard let x = RuntimeBuild(id: a.id), let y = RuntimeBuild(id: b.id) else { return false }
            return RuntimeBuild.isNewer(x, y)
        }
    }

    /// Versions that fold away: older ones that are neither on disk, in use nor recommended.
    /// The newest one always shows, so a release is never hidden behind the recommendation.
    func isFolded(_ row: AppModel.RuntimeRow, active: String?, recommended: (String) -> Bool) -> Bool {
        row.state == .notInstalled && row.id != active && row.id != newestFirst.first?.id && !recommended(row.id)
    }
}
