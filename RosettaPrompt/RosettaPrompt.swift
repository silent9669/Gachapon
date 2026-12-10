// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit

/// Launch Services requests Rosetta before this x86_64-only app can execute.
@main struct RosettaPrompt {
    @MainActor static func main() { NSApplication.shared.terminate(nil) }
}
