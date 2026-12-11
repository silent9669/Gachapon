// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation

/// The graphics layer holds each frame for whole display refreshes, so a limit that doesn't
/// divide the refresh rate rounds down (60 FPS on 144 Hz runs at 48). Such a limit is left
/// to the game's own limiter; an unknown refresh rate keeps the limit.
public enum FrameLimitPolicy {
    public static func applies(limit: Int, refreshRate: Double?) -> Bool {
        guard let refreshRate, refreshRate > 0, limit > 0 else { return true }
        return Int(refreshRate.rounded()) % limit == 0
    }
}
