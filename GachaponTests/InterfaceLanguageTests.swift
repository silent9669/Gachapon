// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Testing
import HoYoPlayAPI
@testable import Gachapon

@Suite @MainActor struct InterfaceLanguageTests {
    @Test func storesAndClearsInTheAppDomainOnly() throws {
        let domain = "lang-\(UUID())", defaults = UserDefaults.standard
        defer { defaults.removePersistentDomain(forName: domain) }
        let before = defaults.persistentDomain(forName: UserDefaults.globalDomain)
        let settings = InterfaceLanguageSettings(appDomain: domain, defaults: defaults, globalLanguages: { ["en"] }, running: "en")
        settings.select(.vi)
        #expect(defaults.persistentDomain(forName: domain)?["AppleLanguages"] as? [String] == ["vi"])
        settings.select(nil)
        #expect(defaults.persistentDomain(forName: domain)?["AppleLanguages"] == nil)
        #expect(NSDictionary(dictionary: before ?? [:]).isEqual(to: defaults.persistentDomain(forName: UserDefaults.globalDomain) ?? [:]))
    }
    @Test func normalizesRegionsAndRejectsOtherLanguages() {
        #expect(InterfaceLanguage(localization: "vi-VN") == .vi)
        #expect(InterfaceLanguage(localization: "en-GB") == .en)
        for id in ["it", "de", "zh-Hans", "ja"] { #expect(InterfaceLanguage(localization: id) == nil) }
        #expect(InterfaceLanguage.allCases == [.en, .vi])
    }
    @Test func systemResolvesFromGlobalLanguages() {
        let domain = "lang-\(UUID())", defaults = UserDefaults.standard
        defer { defaults.removePersistentDomain(forName: domain) }
        let settings = InterfaceLanguageSettings(appDomain: domain, defaults: defaults, globalLanguages: { ["it", "vi"] }, running: "vi")
        #expect(settings.selection == nil && settings.effective == "vi" && !settings.needsRestart)
    }
    @Test func unsupportedOverrideReadsAsSystem() {
        let domain = "lang-\(UUID())", defaults = UserDefaults.standard
        defer { defaults.removePersistentDomain(forName: domain) }
        defaults.setPersistentDomain(["AppleLanguages": ["de"]], forName: domain)
        let settings = InterfaceLanguageSettings(appDomain: domain, defaults: defaults, globalLanguages: { ["vi"] }, running: "en")
        #expect(settings.selection == nil && settings.effective == "vi" && settings.needsRestart)
        defaults.setPersistentDomain(["AppleLanguages": ["vi"]], forName: domain)
        settings.reload()
        #expect(settings.selection == .vi && settings.effective == "vi")
    }
    /// A German choice from before 1.7.0 on a Vietnamese Mac: one restart, then it's settled.
    @Test func aRemovedLanguageIsDroppedAtLaunch() {
        let domain = "lang-\(UUID())", defaults = UserDefaults.standard
        defer { defaults.removePersistentDomain(forName: domain) }
        defaults.setPersistentDomain(["AppleLanguages": ["de"], "kept": 1], forName: domain)
        InterfaceLanguageSettings.discardUnsupportedChoice(appDomain: domain, defaults: defaults)
        #expect(defaults.persistentDomain(forName: domain)?["AppleLanguages"] == nil && defaults.persistentDomain(forName: domain)?["kept"] as? Int == 1)
        #expect(!InterfaceLanguageSettings(appDomain: domain, defaults: defaults, globalLanguages: { ["vi"] }, running: "vi").needsRestart)
        defaults.setPersistentDomain(["AppleLanguages": ["vi-VN"]], forName: domain)
        InterfaceLanguageSettings.discardUnsupportedChoice(appDomain: domain, defaults: defaults)
        #expect(defaults.persistentDomain(forName: domain)?["AppleLanguages"] as? [String] == ["vi-VN"])
    }
    @Test func contentFollowsTheInterfaceOrEnglish() {
        #expect(HoYoPlayLanguage.content(forInterface: "vi") == .viVN)
        #expect(HoYoPlayLanguage.content(forInterface: "it") == .enUS)
    }
}
