// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Observation
import HoYoPlayAPI

enum InterfaceLanguage: String, CaseIterable, Identifiable, Sendable {
    case en, vi
    var id: String { rawValue }
    var endonym: String {
        switch self {
        case .en: "English"
        case .vi: "Tiếng Việt" // comment: Language endonyms do not change with the interface.
        }
    }
    init?(localization: String) {
        guard let code = Locale.Language(identifier: localization).languageCode?.identifier else { return nil }
        self.init(rawValue: code)
    }
}

@MainActor @Observable final class InterfaceLanguageSettings {
    static let runningLocalization = Bundle.main.preferredLocalizations.first ?? "en"
    static var systemName: String { String(localized: "System") }
    private(set) var selection: InterfaceLanguage?
    private let appDomain: String
    private let defaults: UserDefaults
    private let globalLanguages: () -> [String]
    let running: String

    init(appDomain: String = Bundle.main.bundleIdentifier ?? "com.silent9669.gachapon",
        defaults: UserDefaults = .standard,
        globalLanguages: @escaping () -> [String] = {
            UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?["AppleLanguages"] as? [String] ?? ["en"]
        }, running: String = InterfaceLanguageSettings.runningLocalization) {
        self.appDomain = appDomain; self.defaults = defaults; self.globalLanguages = globalLanguages
        self.running = InterfaceLanguage(localization: running)?.rawValue ?? "en"
        reload()
    }
    var effective: String {
        selection?.rawValue ?? Bundle.preferredLocalizations(from: InterfaceLanguage.allCases.map(\.rawValue),
            forPreferences: globalLanguages()).first ?? "en"
    }
    var needsRestart: Bool { effective != running }
    func reload() {
        let stored = defaults.persistentDomain(forName: appDomain)?["AppleLanguages"] as? [String]
        selection = stored?.first.flatMap(InterfaceLanguage.init(localization:))
    }
    /// Drops a saved language Gachapon no longer has. The picker shows it as System, but macOS would
    /// keep starting the app in English and Settings would keep asking for a restart.
    static func discardUnsupportedChoice(appDomain: String = Bundle.main.bundleIdentifier ?? "com.silent9669.gachapon", defaults: UserDefaults = .standard) {
        guard var domain = defaults.persistentDomain(forName: appDomain), let first = (domain["AppleLanguages"] as? [String])?.first,
              InterfaceLanguage(localization: first) == nil else { return }
        domain.removeValue(forKey: "AppleLanguages")
        defaults.setPersistentDomain(domain, forName: appDomain)
    }
    func select(_ language: InterfaceLanguage?) {
        var domain = defaults.persistentDomain(forName: appDomain) ?? [:]
        if let language { domain["AppleLanguages"] = [language.rawValue] }
        else { domain.removeValue(forKey: "AppleLanguages") }
        defaults.setPersistentDomain(domain, forName: appDomain)
        reload()
    }
}

extension HoYoPlayLanguage {
    static func content(forInterface localization: String) -> Self {
        Self(localization: localization) ?? .enUS
    }
}
