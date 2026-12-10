// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation

public enum WinePath {
    public static func windowsPath(for url: URL) -> String {
        "Z:" + url.path.replacingOccurrences(of: "/", with: "\\")
    }
}
