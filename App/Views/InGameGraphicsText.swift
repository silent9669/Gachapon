// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import RuntimeManager
import SwiftUI

/// The names of each game's own graphics entries and options, in its menu's order.
@MainActor enum InGameGraphicsText {
    static func rows(_ settings: GameGraphicsRequest.Settings) -> [(id: String, title: LocalizedStringKey)] {
        switch settings {
        case .zenless: [("9", "Render resolution"), ("10", "Shadows"), ("13", "Volumetric fog"), ("15", "Reflections"), ("16", "Effects"),
            ("12155", "Global illumination"), ("13162", "High-precision animation"), ("22004", "Super resolution"), ("22005", "Super resolution quality"),
            (ZenlessGraphics.frameGeneration, "Frame generation")]
        case .genshin: [("2", "Render resolution"), ("3", "Shadows"), ("4", "Visual effects"), ("5", "Effects"), ("6", "Environment detail"),
            ("8", "Anti-aliasing"), ("9", "Volumetric fog"), ("10", "Reflections"), ("11", "Motion blur"), ("13", "Crowd density"),
            ("15", "Subsurface scattering"), ("17", "Anisotropic filtering"), ("19", "Global illumination")]
        case .starRail: [("RenderScale", "Render resolution"), ("ShadowQuality", "Shadows"), ("LightQuality", "Lighting"), ("CharacterQuality", "Characters"),
            ("EnvDetailQuality", "Environment detail"), ("ReflectionQuality", "Reflections"), ("SFXQuality", "Effects"), ("BloomQuality", "Bloom")]
        case .screenOnly: []
        }
    }

    static func name(_ settings: GameGraphicsRequest.Settings, _ id: String, _ value: Int) -> String {
        if id == "RenderScale" { return value.formatted(.percent) }
        let off = String(localized: "Off"), on = String(localized: "On"), veryHigh = String(localized: "Very high")
        let quality = [GameGraphicsLevel.low, .medium, .high].map(GameSettingsSections.name(of:)), lowest = GameSettingsSections.name(of: .lowest)
        let percent = { (values: [Int]) in values.map { $0.formatted(.percent) } }
        let names: [String] = switch (settings, id) {
        case (.starRail, _): [off, lowest] + quality + [veryHigh]
        case (.zenless, "9"): percent([80, 100, 120])
        case (.zenless, "10"), (.zenless, "12155"): quality
        case (.zenless, "13"), (.zenless, "15"): [off] + quality
        case (.zenless, "16"): [lowest] + quality
        case (.zenless, "13162"): [off, String(localized: "Automatic"), on]
        case (.zenless, "22004"), (.zenless, ZenlessGraphics.frameGeneration): [off, "DLSS", "FSR"]
        case (.zenless, "22005"): [String(localized: "Ultra performance"), String(localized: "Performance"), String(localized: "Balanced"), String(localized: "Quality"), "DLAA"]
        case (.genshin, "2"): percent([60, 80, 100, 110, 120, 130, 140, 150, 90])
        case (.genshin, "3"), (.genshin, "4"), (.genshin, "5"), (.genshin, "6"): [lowest] + quality + [veryHigh]
        case (.genshin, "8"): [off, "FSR 2", "SMAA"]
        case (.genshin, "9"), (.genshin, "10"): [off, on]
        case (.genshin, "11"): [off, quality[0], quality[2], veryHigh]
        case (.genshin, "13"): [quality[0], quality[2]]
        case (.genshin, "15"), (.genshin, "19"): [off, quality[1], quality[2]]
        case (.genshin, "17"): ["1×", "2×", "4×", "8×", "16×"]
        default: []
        }
        return names.indices.contains(value) ? names[value] : value.formatted()
    }
}
