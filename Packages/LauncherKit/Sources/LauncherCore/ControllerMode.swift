// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.

/// The controller the player uses. PlayStation keeps a DualSense a native pad, so games
/// show PlayStation buttons. Xbox shows the pad to games as an XInput pad through Wine's
/// SDL backend: it rumbles over USB and Bluetooth, but games draw Xbox buttons.
/// Automatic picks per game: XInput where only XInput vibrates, native everywhere else.
public enum ControllerMode: String, Codable, CaseIterable, Sendable {
    case automatic
    case playStation
    case xbox

    /// ZZZ never vibrates a native DualSense over Bluetooth (not even on Windows), and its USB
    /// haptics need the pad's audio channel, which Wine lacks; XInput vibrates on both (verified
    /// 2026-11-21). The other games keep PlayStation buttons, with Gachapon's sound haptics.
    public func usesXInputCompatibility(for family: GameFamily?) -> Bool {
        switch self {
        case .automatic: family == .zzz
        case .playStation: false
        case .xbox: true
        }
    }
}
