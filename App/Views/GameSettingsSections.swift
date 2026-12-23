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
    @State private var inGame: [ZenlessGraphics.Entry: Int]?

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
                if let inGame { InGameGraphicsPanel(own: inGame, settings: settings) }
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
        .task(id: model.gameRecord(game.id)?.installPath) {
            guard LaunchResolver.gameGraphicsSettings(game.id) == .zenless, let record = model.gameRecord(game.id),
                  let definition = GameDefinition.find(game.id) else { return }
            let folder = record.installPath.appendingPathComponent(definition.dataDirectoryName)
            let support = model.paths.root, id = game.id
            inGame = await Task.detached { ZenlessGraphics.own(dataFolder: folder, supportRoot: support, gameID: id) }.value
        }
    }
}

/// The game's own graphics menu, each entry adjustable. Changes apply at the next launch.
private struct InGameGraphicsPanel: View {
    let own: [ZenlessGraphics.Entry: Int]
    @Binding var settings: LaunchSettings

    private static let rows: [(ZenlessGraphics.Entry, LocalizedStringKey)] = [
        (.renderResolution, "Render resolution"), (.shadows, "Shadows"), (.volumetricFog, "Volumetric fog"), (.reflections, "Reflections"),
        (.effects, "Effects"), (.globalIllumination, "Global illumination"), (.characterAnimation, "High-precision animation"),
    ]

    var body: some View {
        StripPanel(title: "In-game graphics") {
            ForEach(Self.rows.filter { own[$0.0] != nil }, id: \.0) { entry, title in
                PanelRow(hairline: entry != Self.rows.last?.0) {
                    Text(title).lineLimit(1).minimumScaleFactor(0.8)
                } control: {
                    Picker(title, selection: selection(entry)) {
                        ForEach(0..<entry.optionCount, id: \.self) { Text(Self.name(entry, $0)).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
        }
        .buttonBorderShape(.capsule)
    }

    /// What the entry will be at the next launch: the player's single choice, the level's, or the game's own.
    private func selection(_ entry: ZenlessGraphics.Entry) -> Binding<Int> {
        let base = settings.gameGraphics.map { ZenlessGraphics.preview($0)[entry]! } ?? own[entry]!
        return Binding(
            get: { settings.inGameOptions?[entry.rawValue] ?? base },
            set: { value in
                var options = settings.inGameOptions ?? [:]
                options[entry.rawValue] = value == base ? nil : value
                settings.inGameOptions = options.isEmpty ? nil : options
            }
        )
    }

    private static func name(_ entry: ZenlessGraphics.Entry, _ value: Int) -> String {
        let off = String(localized: "Off"), quality = [GameGraphicsLevel.low, .medium, .high].map(GameSettingsSections.name(of:))
        let names: [String] = switch entry {
        case .preset: []
        case .renderResolution: [80, 100, 120].map { $0.formatted(.percent) }
        case .shadows, .globalIllumination: quality
        case .volumetricFog, .reflections: [off] + quality
        case .effects: [GameSettingsSections.name(of: .lowest)] + quality
        case .characterAnimation: [off, String(localized: "Automatic"), String(localized: "On")]
        }
        return names.indices.contains(value) ? names[value] : value.formatted()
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
    @State private var showsSetupSheet = false
    @State private var customFpsTarget = false
    @State private var mac = MacProfile.current()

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

    /// A level replaces the single choices made before it.
    private var gameGraphics: Binding<GameGraphicsLevel?> {
        Binding(
            get: { settings.wrappedValue.gameGraphics },
            set: { level in
                var value = settings.wrappedValue
                value.gameGraphics = level; value.inGameOptions = nil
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
                .toggleStyle(.switch)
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
                Picker("Graphics", selection: settings.backend) {
                    Text("D3DMetal", comment: "Graphics backend name; usually not translated").tag(RuntimeBackend.d3dmetal)
                    Text("DXMT", comment: "Graphics backend name; usually not translated").tag(RuntimeBackend.dxmt)
                }
                .pickerStyle(.segmented)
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
                    Picker("Frame limit", selection: settings.frameLimit) {
                        Text("Off").tag(Int?.none)
                        ForEach(LaunchSettings.frameLimits, id: \.self) { fps in
                            Text(fps.formatted()).tag(Int?.some(fps))
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    Picker("Frame limit", selection: settings.frameLimit) {
                        Text("Off").tag(Int?.none)
                        ForEach(LaunchSettings.frameLimits, id: \.self) { fps in
                            Text(fps.formatted()).tag(Int?.some(fps))
                        }
                    }
                    .pickerStyle(.menu)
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
                    Picker("Target", selection: genshinFpsCustom) {
                        Text(120.formatted()).tag(false)
                        Text("Custom").tag(true)
                    }
                    .pickerStyle(.segmented)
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
                    Picker("Display", selection: displayID) {
                        Text("Main Display").tag(String?.none)
                        ForEach(model.connectedDisplays, id: \.id) { display in
                            Text(Self.name(of: display.name)).tag(String?.some(display.id))
                        }
                        if let missing = missingDisplay {
                            Text("\(Self.name(of: missing.name)) (Not Connected)",
                                comment: "A chosen display that is unplugged; the argument is its name")
                                .tag(String?.some(missing.id))
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
            if let kind = LaunchResolver.gameGraphicsSettings(game.id) {
                if kind != .screenOnly {
                    PanelRow {
                        cell("In-game graphics", settings.wrappedValue.gameGraphics.map { $0 == .high ? .heavy : $0 == .medium ? .moderate : .light } ?? .light)
                    } control: {
                        Picker("In-game graphics", selection: gameGraphics) {
                            Text("Game's own").tag(GameGraphicsLevel?.none)
                            ForEach(GameGraphicsLevel.allCases, id: \.self) { Text(Self.name(of: $0)).tag(GameGraphicsLevel?.some($0)) }
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                }
                PanelRow {
                    Text("Fullscreen")
                } control: {
                    Picker("Fullscreen", selection: settings.fullscreen) {
                        Text("Game's own").tag(Bool?.none)
                        Text("On").tag(Bool?.some(true))
                        Text("Off").tag(Bool?.some(false))
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                PanelRow {
                    Text("Resolution")
                } control: {
                    Picker("Resolution", selection: settings.resolutionScale) {
                        Text("Game's own").tag(Int?.none)
                        ForEach(LaunchSettings.resolutionScales, id: \.self) { Text($0.formatted(.percent)).tag(Int?.some($0)) }
                    }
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
                    .toggleStyle(.switch)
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
        .sheet(isPresented: $showsFpsRisk) {
            FpsRiskSheet(gameName: game.name) {
                model.acknowledgeGenshinFpsRisk()
                do { try model.setGenshinFpsUnlock(true, for: game.id) } catch { model.show(error) }
            }
        }
    }

}
