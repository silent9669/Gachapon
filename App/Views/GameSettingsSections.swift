// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Launch
import LauncherCore
import RuntimeManager
import SwiftUI

/// One game's launch settings in a sheet, opened from its poster or the chips on its page.
struct GameSettingsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let game: LauncherGame

    /// The entries the game has saved; Genshin and Star Rail save theirs after the first change in the game.
    private var inGame: [String: Int]? { model.inGameGraphics[game.id]?.own }

    private var settings: Binding<LaunchSettings> {
        Binding(get: { model.launchSettings(for: game.id) },
            set: { value in do { try model.saveLaunchSettings(value, for: game.id) } catch { model.show(error) } })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                GameAvatar(game: game, art: model.gameArt[game.id], size: 44)
                Text(game.name).font(.title2.weight(.semibold))
            }
            HStack(alignment: .top, spacing: 16) {
                GameSettingsSections(game: game).frame(width: 440)
                if let inGame, let kind = LaunchResolver.gameGraphicsSettings(game.id) { InGameGraphicsPanel(game: game, kind: kind, own: inGame, settings: settings) }
            }
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.mgPrimary)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: inGame == nil ? 480 : 820)
        .presentationPreventsAppTermination(false)
        .task(id: model.gameRecord(game.id)?.installPath) { await model.refreshInGameGraphics(game.id) }
    }
}

/// The game's own graphics menu, each entry adjustable. Changes apply at the next launch.
private struct InGameGraphicsPanel: View {
    let game: LauncherGame
    let kind: GameGraphicsRequest.Settings
    let own: [String: Int]
    @Binding var settings: LaunchSettings

    var body: some View {
        StripPanel(title: "In-game graphics") {
            let rows = InGameGraphicsText.rows(kind).filter {
                own[$0.id] != nil && (kind != .zenless || LaunchResolver.supportsUpscaler(game.id, settings: settings) || ZenlessGraphics.Entry(rawValue: $0.id)?.isSeparate != true)
            }
            ForEach(rows, id: \.id) { id, title in
                PanelRow(hairline: id != rows.last?.id) {
                    Text(title).lineLimit(1).minimumScaleFactor(0.8)
                } control: {
                    GlassPicker(title, selection: selection(id), options: options(id).map { ($0, name(id, $0)) })
                    .labelsHidden()
                    .fixedSize()
                }
            }
        }
        .buttonBorderShape(.capsule)
    }

    /// Choices are saved as FSR; the other engines run DLSS in its place.
    private func name(_ id: String, _ value: Int) -> String {
        let shown = kind == .zenless ? ZenlessGraphics.matching([id: value], dlss: LaunchResolver.usesDLSS(game.id, settings: settings))[id] : value
        return InGameGraphicsText.name(kind, id, shown ?? value)
    }

    /// The game's own choice, with ZZZ's DLSS read as the FSR it's saved as.
    private func own(_ id: String) -> Int? {
        kind == .zenless ? own[id].flatMap { ZenlessGraphics.matching([id: $0], dlss: false)[id] } : own[id]
    }

    /// The menu's options, and the game's own choice when it's none of them.
    private func options(_ id: String) -> [Int] {
        let options = InGameGraphics.options(id, settings: kind)
        return own(id).map { options.contains($0) ? options : options + [$0] } ?? options
    }

    /// What the entry will be at the next launch: the player's single choice, the level's, or the game's own.
    private func selection(_ id: String) -> Binding<Int> {
        let base = settings.gameGraphics.flatMap { InGameGraphics.level($0, settings: kind)[id] } ?? own(id) ?? 0
        return Binding(
            get: { settings.inGameOptions?[id] ?? base },
            set: { value in
                var options = settings.inGameOptions ?? [:]
                options[id] = value == base ? nil : value
                settings.inGameOptions = options.isEmpty ? nil : options
            }
        )
    }
}

/// How one game launches, right on its page. Every change is saved at once and applies the next time Play is pressed.
/// The strip draws it as one compact panel: fixed-height hairline rows, labels left, controls right.
struct GameSettingsSections: View {
    @Environment(AppModel.self) private var model
    let game: LauncherGame
    /// The install sheet applies the recommendation itself, so it hides Set Up.
    var showsSetup = true

    @State private var showsFpsRisk = false
    @State private var asksForEngine: GameEngine?
    @State private var showsSetupSheet = false
    @State private var customFpsTarget = false
    @State private var mac = MacProfile.current()

    private var gamesOwn: String { String(localized: "Game's own") }

    private var frameLimits: [(value: Int?, name: String)] {
        [(nil, String(localized: "Off"))] + LaunchSettings.frameLimits.map { ($0, $0.formatted()) }
    }

    private var displays: [(value: String?, name: String)] {
        var result: [(value: String?, name: String)] = [(nil, String(localized: "Main Display"))]
        result += model.connectedDisplays.map { ($0.id, Self.name(of: $0.name)) }
        if let missing = missingDisplay {
            result.append((missing.id, String(localized: "\(Self.name(of: missing.name)) (Not Connected)",
                comment: "A chosen display that is unplugged; the argument is its name")))
        }
        return result
    }

    private var settings: Binding<LaunchSettings> {
        Binding(
            get: { model.launchSettings(for: game.id) },
            set: { newValue in
                do { try model.saveLaunchSettings(newValue, for: game.id) } catch { model.show(error) }
            }
        )
    }

    /// With one display there is nothing to choose, unless a choice was saved while another was connected.
    private var offersDisplayChoice: Bool {
        model.connectedDisplays.count > 1 || settings.wrappedValue.display != nil
    }

    private var missingDisplay: DisplayChoice? {
        guard let chosen = settings.wrappedValue.display,
            !model.connectedDisplays.contains(where: { $0.id == chosen.id }) else { return nil }
        return chosen
    }

    /// Selects by ID so a display that reports a new name still matches the saved choice.
    private var displayID: Binding<String?> {
        Binding(
            get: { settings.wrappedValue.display?.id },
            set: { id in
                var value = settings.wrappedValue
                if let id {
                    let name = model.connectedDisplays.first { $0.id == id }?.name ?? value.display?.name ?? ""
                    value.display = DisplayChoice(id: id, name: name)
                } else {
                    value.display = nil
                }
                settings.wrappedValue = value
            }
        )
    }

    /// A level replaces the single choices made before it, except super resolution and frame generation.
    private var gameGraphics: Binding<GameGraphicsLevel?> {
        Binding(
            get: { settings.wrappedValue.gameGraphics },
            set: { level in
                var value = settings.wrappedValue
                value.gameGraphics = level; value.menuOptions = nil
                settings.wrappedValue = value
            }
        )
    }

    static func name(of level: GameGraphicsLevel) -> String {
        switch level {
        case .lowest: String(localized: "Lowest", comment: "In-game graphics quality level")
        case .low: String(localized: "Low", comment: "In-game graphics quality level")
        case .medium: String(localized: "Medium", comment: "In-game graphics quality level")
        case .high: String(localized: "High", comment: "In-game graphics quality level")
        }
    }

    private static func name(of display: String) -> String {
        display.isEmpty ? String(localized: "Unnamed Display") : display
    }

    /// Star Rail stores its frame rate in its own settings, which accept 30, 60 or 120.
    private var offersStarRailUnlock: Bool { LaunchResolver.offersStarRailUnlock(game.id) }

    /// Turning the unlock on lifts a lower frame limit, so the unlock isn't silently capped.
    private var unlockFPS: Binding<Bool> {
        Binding(
            get: { settings.wrappedValue.unlockFPS },
            set: { isOn in
                var value = settings.wrappedValue
                value.unlockFPS = isOn
                if isOn, let limit = value.frameLimit, limit < value.unlockTarget { value.frameLimit = value.unlockTarget }
                settings.wrappedValue = value
            }
        )
    }

    /// The first time it's turned on, the risk warning has to be confirmed before the switch moves.
    private var genshinFpsUnlock: Binding<Bool> {
        Binding(
            get: { model.genshinFpsUnlock(for: game.id) },
            set: { isOn in
                if isOn, !model.genshinFpsRiskAcknowledged {
                    showsFpsRisk = true
                    return
                }
                do { try model.setGenshinFpsUnlock(isOn, for: game.id) } catch { model.show(error) }
            }
        )
    }

    private var genshinFpsTarget: Binding<Int> {
        Binding(
            get: { model.genshinFpsTarget(for: game.id) },
            set: { target in
                do { try model.setGenshinFpsTarget(target, for: game.id) } catch { model.show(error) }
            }
        )
    }

    private var genshinFpsCustom: Binding<Bool> {
        Binding(
            get: { customFpsTarget },
            set: { custom in
                customFpsTarget = custom
                if !custom { genshinFpsTarget.wrappedValue = 120 }
            }
        )
    }

    private var genshinTarget: Int? {
        model.offersGenshinFps(for: game.id) && model.genshinFpsUnlock(for: game.id) ? model.genshinFpsTarget(for: game.id) : nil
    }

    private var frames: Int { settings.wrappedValue.frameLimit ?? genshinTarget ?? PerformanceEstimate.frames(for: settings.wrappedValue) }

    /// Only Zenless Zone Zero has a DirectX 12 renderer, and only D3DMetal runs it.
    private var offersDirectX12: Bool { Recipes.recipe(for: game.id)?.supportsDirectX12 == true }

    /// One setting row: label (with its load dot) left, the switch sharing the
    /// trailing edge with the segmented pickers. Labels shrink before they truncate.
    private func toggleRow(_ title: LocalizedStringKey, _ level: LoadLevel,
        isOn: Binding<Bool>, hairline: Bool = true, disabled: Bool = false) -> some View {
        PanelRow(hairline: hairline) {
            cell(title, level)
        } control: {
            Toggle(title, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.mgSwitch)
                .controlSize(.small)
                .disabled(disabled)
                .gamepadTarget("setting-\(String(describing: title))") { if !disabled { isOn.wrappedValue.toggle() } }
        }
    }

    /// A row label: one line, shrinking before it truncates.
    private func cell(_ title: LocalizedStringKey, _ level: LoadLevel) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            // Only a setting that costs something is marked.
            if level != .light { LoadDot(level: level) }
        }
    }

    /// The one toggle that depends on the game: DirectX 12 for ZZZ, the FPS unlocks for
    /// Star Rail and Genshin, nothing for a game without one.
    @ViewBuilder private var perGameToggle: some View {
        if offersDirectX12 {
            toggleRow("DirectX 12", settings.wrappedValue.directX12 ? PerformanceEstimate.directX12Level(mac: mac) : .light,
                isOn: settings.directX12, disabled: settings.wrappedValue.backend != .d3dmetal)
            PanelRow {
                Text("Engine")
            } control: {
                GlassPicker("Engine", selection: Binding(get: { settings.wrappedValue.engine }, set: {
                    // The other engines go through their warning.
                    if $0 == .rosetta { settings.engine.wrappedValue = $0 } else { asksForEngine = $0 }
                }), options: GameEngine.allCases.map { ($0, $0 == .rosetta ? CrossArchSheet.name($0) : String(localized: "\(CrossArchSheet.name($0)) (Beta)")) })
                .labelsHidden()
                .fixedSize()
                .disabled(settings.wrappedValue.backend != .d3dmetal)
            }
        } else if offersStarRailUnlock {
            toggleRow("Unlock 120 FPS", unlockFPS.wrappedValue ? PerformanceEstimate.level(frames: settings.wrappedValue.unlockTarget, mac: mac) : .light,
                isOn: unlockFPS)
        } else if model.offersGenshinFps(for: game.id) {
            toggleRow("Unlock frame rate", genshinFpsUnlock.wrappedValue ? PerformanceEstimate.level(frames: genshinFpsTarget.wrappedValue, mac: mac) : .light,
                isOn: genshinFpsUnlock)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
        StripPanel(title: "Settings") {
            PanelContent(height: 44) {
                HStack {
                    LoadSummary(estimate: PerformanceEstimate.estimate(settings.wrappedValue, mac: mac, genshinTarget: genshinTarget), compact: true)
                    Spacer(minLength: 8)
                    if showsSetup {
                        Button("Set Up…") { showsSetupSheet = true }
                            .buttonStyle(.mgSecondary)
                            .controlSize(.small)
                            .help("Recommended settings and dependencies for this Mac")
                            .gamepadTarget("setting-setup") { showsSetupSheet = true }
                    }
                }
            }
            PanelRow {
                Text("Graphics")
            } control: {
                GlassPicker("Graphics", selection: settings.backend, style: .segmented, options: [(.d3dmetal, "D3DMetal"), (.dxmt, "DXMT")])
                .labelsHidden()
                .fixedSize()
                .gamepadTarget("setting-graphics") {
                    settings.backend.wrappedValue = settings.backend.wrappedValue == .d3dmetal ? .dxmt : .d3dmetal
                }
            }
            PanelRow {
                cell("Frame limit", PerformanceEstimate.level(frames: frames, mac: mac))
            } control: {
                // Six segments need ~240 pt; a menu keeps the label whole when
                // the strip column is too narrow for the segmented control.
                ViewThatFits(in: .horizontal) {
                    GlassPicker("Frame limit", selection: settings.frameLimit, style: .segmented, options: frameLimits)
                    .labelsHidden()
                    .fixedSize()
                    GlassPicker("Frame limit", selection: settings.frameLimit, options: frameLimits)
                    .labelsHidden()
                    .fixedSize()
                }
                .gamepadTarget("setting-frame-limit") {
                    let limits: [Int?] = [nil] + LaunchSettings.frameLimits
                    let index = limits.firstIndex(of: settings.frameLimit.wrappedValue) ?? 0
                    settings.frameLimit.wrappedValue = limits[(index + 1) % limits.count]
                }
            }
            if model.offersGenshinFps(for: game.id), genshinFpsUnlock.wrappedValue {
                PanelRow {
                    Text("Target")
                } control: {
                    GlassPicker("Target", selection: genshinFpsCustom, style: .segmented, options: [(false, 120.formatted()), (true, String(localized: "Custom"))])
                    .labelsHidden()
                    .fixedSize()
                }
                if customFpsTarget {
                    PanelRow {
                        Text("Frames per second")
                    } control: {
                        TextField("Frames per second", value: genshinFpsTarget, format: .number,
                            prompt: Text(verbatim: "61–360"))
                            .labelsHidden()
                            .frame(width: 72)
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
            if offersDisplayChoice {
                PanelRow {
                    Text("Display")
                } control: {
                    GlassPicker("Display", selection: displayID, options: displays)
                    .labelsHidden()
                    .fixedSize()
                }
            }
            if let kind = LaunchResolver.gameGraphicsSettings(game.id) {
                if kind != .screenOnly {
                    PanelRow {
                        cell("In-game graphics", settings.wrappedValue.gameGraphics.map { $0 == .high ? .heavy : $0 == .medium ? .moderate : .light } ?? .light)
                    } control: {
                        GlassPicker("In-game graphics", selection: gameGraphics,
                            options: [(nil, gamesOwn)] + GameGraphicsLevel.allCases.map { ($0, Self.name(of: $0)) })
                        .labelsHidden()
                        .fixedSize()
                    }
                }
                PanelRow {
                    Text("Fullscreen")
                } control: {
                    GlassPicker("Fullscreen", selection: settings.fullscreen,
                        options: [(nil, gamesOwn), (true, String(localized: "On")), (false, String(localized: "Off"))])
                    .labelsHidden()
                    .fixedSize()
                }
                PanelRow {
                    Text("Resolution")
                } control: {
                    GlassPicker("Resolution", selection: settings.resolutionScale,
                        options: [(nil, gamesOwn)] + LaunchSettings.resolutionScales.map { ($0, $0.formatted(.percent)) })
                    .labelsHidden()
                    .fixedSize()
                    // A windowed game keeps the size of its window.
                    .disabled(settings.wrappedValue.fullscreen == false)
                }
                if settings.wrappedValue.gameGraphics != nil || settings.wrappedValue.fullscreen != nil || settings.wrappedValue.resolutionScale != nil
                    || settings.wrappedValue.inGameOptions != nil {
                    PanelRow {
                        Spacer()
                    } control: {
                        // The game's saved values come back the next time it starts.
                        Button("Restore In-Game Settings") {
                            var value = settings.wrappedValue
                            value.gameGraphics = nil; value.fullscreen = nil; value.resolutionScale = nil; value.inGameOptions = nil
                            settings.wrappedValue = value
                        }
                        .buttonStyle(.mgSecondary)
                        .controlSize(.small)
                    }
                }
            }
            perGameToggle
            toggleRow("Retina resolution", settings.wrappedValue.retina ? PerformanceEstimate.retinaLevel(mac: mac) : .light,
                isOn: settings.retina)
            toggleRow("Performance overlay", .light, isOn: settings.metalHUD)
            toggleRow("Discord quests", .light, isOn: settings.discordDetection)
                .help("Discord shows the game as verified and counts quests. Game Mode stays off for this game.")
            if model.offersSurround(for: game.id) {
                toggleRow("Surround sound", .light, isOn: settings.surroundSound)
            }
            PanelRow(hairline: false) {
                Text("Compatibility patches")
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            } control: {
                Toggle("Compatibility patches", isOn: settings.compatibilityPatches)
                    .labelsHidden()
                    .toggleStyle(.mgSwitch)
                    .controlSize(.small)
                    .gamepadTarget("setting-compatibility") { settings.compatibilityPatches.wrappedValue.toggle() }
            }
        }
        // The only note the page keeps: HoYoverse may treat the FPS helper as third-party.
        if model.offersGenshinFps(for: game.id) {
            Text("Loads a small helper into the game that raises its 60 FPS limit. HoYoverse may treat it as a third-party tool, so use it at your own risk.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        }
        // Sheets don't take the shape from the window.
        .buttonBorderShape(.capsule)
        .onAppear { customFpsTarget = model.genshinFpsTarget(for: game.id) != 120 }
        .sheet(isPresented: $showsSetupSheet) { RuntimeSetupSheet(game: game) }
        .sheet(item: $asksForEngine) { engine in CrossArchSheet(gameName: game.name, engine: engine) { settings.engine.wrappedValue = engine } }
        .sheet(isPresented: $showsFpsRisk) {
            FpsRiskSheet(gameName: game.name) {
                model.acknowledgeGenshinFpsRisk()
                do { try model.setGenshinFpsUnlock(true, for: game.id) } catch { model.show(error) }
            }
        }
    }

}
