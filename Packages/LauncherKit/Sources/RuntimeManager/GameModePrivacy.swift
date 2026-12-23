// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation

/// Generated helpers have their own bundle localization. These translations
/// belong in InfoPlist.strings, independently of the launcher's current language.
enum GameModePrivacy {
    static let key = "NSLocalNetworkUsageDescription"
    static let english = "The game connects to a helper on this Mac that Gachapon starts for the session."
    static let descriptions = [
        "en": english,
        "vi": "Trò chơi kết nối với một tiến trình hỗ trợ trên máy Mac này do Gachapon khởi chạy cho phiên chơi.",
    ]
}
