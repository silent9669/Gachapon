// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import SwiftUI

/// Gachapon uses the system's own look: native sidebar, Liquid Glass controls and system colors.
/// This file only holds the app's name and project links.
enum Brand {
    static let appName = "Gachapon"
    static let sourceURL = URL(string: "https://github.com/silent9669/Gachapon")!
    /// Required by the GPL section 7(b) term in NOTICE: the About screen keeps this link.
    static let originURL = URL(string: "https://github.com/deruta74/MacGacha")!
}

extension View {
    /// A Liquid Glass surface with continuous corners.
    func glassCard(radius: CGFloat = 22) -> some View {
        glassEffect(.regular, in: .rect(cornerRadius: radius, style: .continuous))
    }
}
