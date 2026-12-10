// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Launch
import LauncherCore
import RuntimeManager
import SwiftUI

/// How games run, on one page of glass cards: graphics shared by every game, the game
/// session (Game Mode, controller) and what the Mac does while a game is open.
struct PlaySettingsView: View {
    @Environment(AppModel.self) private var model

    private var reference: LauncherGame? {
        model.visibleGames.first { model.gameRecord($0.id) != nil } ?? model.visibleGames.first
    }

    var body: some View {
        VStack(spacing: 16) {
            // Three equal-height glass cards for settings shared by every game.
            HStack(alignment: .top, spacing: 16) {
                if let reference {
                    GraphicsCard(reference: reference)
                }
                SettingsCard("Game", symbol: "gamecontroller") {
                    SettingRow("Game Mode for games", symbol: "bolt.fill") {
                        Toggle("Game Mode for games", isOn: Binding(get: { model.gameModeEnabled }, set: { model.gameModeEnabled = $0 }))
                    }
                    SettingRow("Controller", symbol: "logo.playstation") {
                        Picker("Controller", selection: Binding(get: { model.controllerMode }, set: { model.controllerMode = $0 })) {
                            Text(verbatim: ControllerMode.playStation.optionTitle).tag(ControllerMode.playStation)
                            Text(verbatim: ControllerMode.xbox.optionTitle).tag(ControllerMode.xbox)
                        }
                        .pickerStyle(.segmented)
                        .fixedSize()
                    }
                    SettingRow("Save session logs", symbol: "doc.text") {
                        Toggle("Save session logs", isOn: Binding(get: { model.sessionLogsEnabled }, set: { model.sessionLogsEnabled = $0 }))
                    }
                }
                WhilePlayingCard(boost: model.playBoost)
            }
            .fixedSize(horizontal: false, vertical: true)
            PerGameCard()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .pageBackground()
        .themedSurface()
        .navigationTitle("Play Settings")
    }
}

/// Graphics shared by every game: the estimated load, then one symbol row per setting.
private struct GraphicsCard: View {
    @Environment(AppModel.self) private var model
    let reference: LauncherGame
    @State private var mac = MacProfile.current()

    /// Reads the reference game; writes the shared fields to every visible game.
    private var settings: Binding<LaunchSettings> {
        Binding(
            get: { model.launchSettings(for: reference.id) },
            set: { newValue in
                do {
                    for game in model.visibleGames {
                        var value = model.launchSettings(for: game.id)
                        value.backend = newValue.backend; value.frameLimit = newValue.frameLimit
                        value.retina = newValue.retina; value.metalHUD = newValue.metalHUD
                        value.compatibilityPatches = newValue.compatibilityPatches
                        try model.saveLaunchSettings(value, for: game.id)
                    }
                } catch { model.show(error) }
            }
        )
    }

    var body: some View {
        SettingsCard("Graphics", symbol: "cpu") {
            LoadSummary(estimate: PerformanceEstimate.estimate(settings.wrappedValue, mac: mac), compact: true)
                .padding(.bottom, 4)
            SettingRow("Graphics", symbol: "square.stack.3d.up") {
                Picker("Graphics", selection: settings.backend) {
                    Text("D3DMetal", comment: "Graphics backend name; usually not translated").tag(RuntimeBackend.d3dmetal)
                    Text("DXMT", comment: "Graphics backend name; usually not translated").tag(RuntimeBackend.dxmt)
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            SettingRow("Frame limit", symbol: "speedometer") {
                Picker("Frame limit", selection: settings.frameLimit) {
                    Text("Off").tag(Int?.none)
                    ForEach([30, 60, 90, 120], id: \.self) { Text($0.formatted()).tag(Int?.some($0)) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            SettingRow("Retina resolution", symbol: "display") { Toggle("Retina resolution", isOn: settings.retina) }
            SettingRow("Performance overlay", symbol: "chart.xyaxis.line") { Toggle("Performance overlay", isOn: settings.metalHUD) }
            SettingRow("Compatibility patches", symbol: "bandage") { Toggle("Compatibility patches", isOn: settings.compatibilityPatches) }
        }
    }
}

/// Options only one game has (frame-rate unlock, DirectX 12, surround, display) behind its avatar;
/// graphics and frame limit above apply to every game, so nothing here overrides them.
private struct PerGameCard: View {
    @Environment(AppModel.self) private var model
    @State private var editing: LauncherGame?

    private func extras(_ game: LauncherGame, _ settings: LaunchSettings) -> String {
        var parts: [String] = []
        if settings.directX12 { parts.append("DirectX 12") }
        if settings.unlockFPS { parts.append("\(settings.unlockTarget) FPS") }
        if model.genshinFpsUnlock(for: game.id) { parts.append("\(model.genshinFpsTarget(for: game.id)) FPS") }
        if settings.surroundSound && model.offersSurround(for: game.id) { parts.append(String(localized: "Surround sound")) }
        return parts.isEmpty ? "—" : parts.joined(separator: " · ")
    }

    var body: some View {
        SettingsCard("Game Extras", symbol: "slider.horizontal.below.square.and.square.filled") {
            HStack(spacing: 16) {
                ForEach(model.visibleGames) { game in
                    let settings = model.launchSettings(for: game.id)
                    Button { editing = game } label: {
                        VStack(spacing: 10) {
                            GameAvatar(game: game, art: model.gameArt[game.id], size: 56)
                            Text(game.name).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                            Text(verbatim: extras(game, settings))
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20, style: .continuous))
                    .help(Text(verbatim: game.name))
                }
            }
            .frame(maxHeight: .infinity)
        }
        .sheet(item: $editing) { game in
            VStack(alignment: .trailing, spacing: 12) {
                GameSettingsSections(game: game, gameSpecificOnly: true)
                Button("Done") { editing = nil }.keyboardShortcut(.defaultAction)
            }
            .padding(20)
            .frame(width: 460)
        }
    }
}

/// Keep awake, hide other apps and the user's own Shortcuts (such as Set Focus) around play.
private struct WhilePlayingCard: View {
    @Bindable var boost: PlayBoost

    var body: some View {
        SettingsCard("While Playing", symbol: "moon.stars") {
            SettingRow("Keep Mac awake", symbol: "sun.max") { Toggle("Keep Mac awake", isOn: $boost.settings.keepAwake) }
            SettingRow("Hide other apps", symbol: "eye.slash") { Toggle("Hide other apps", isOn: $boost.settings.hideOtherApps) }
            SettingRow("Hide Gachapon", symbol: "macwindow") {
                Toggle("Hide Gachapon", isOn: Binding(get: { boost.settings.hideLauncher ?? false }, set: { boost.settings.hideLauncher = $0 }))
            }
            SettingRow("When a game starts", symbol: "play.circle") { shortcutPicker("When a game starts", selection: $boost.settings.startShortcut) }
            SettingRow("When the game quits", symbol: "stop.circle") { shortcutPicker("When the game quits", selection: $boost.settings.endShortcut) }
        }
        .task { await boost.refreshShortcuts() }
    }

    private func shortcutPicker(_ title: LocalizedStringKey, selection: Binding<String?>) -> some View {
        Picker(title, selection: selection) {
            Text("None").tag(String?.none)
            ForEach(boost.availableShortcuts, id: \.self) { Text(verbatim: $0).tag(String?.some($0)) }
            if let chosen = selection.wrappedValue, !boost.availableShortcuts.contains(chosen) {
                Text(verbatim: chosen).tag(String?.some(chosen))
            }
        }
        .fixedSize()
        .help("Runs one of your Shortcuts, such as Set Focus")
    }
}

/// A titled Liquid Glass card.
private struct SettingsCard<Content: View>: View {
    let title: LocalizedStringKey
    let symbol: String
    @ViewBuilder let content: Content

    init(_ title: LocalizedStringKey, symbol: String, @ViewBuilder content: () -> Content) {
        self.title = title; self.symbol = symbol; self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol).font(.headline)
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
    }
}

/// A symbol and name on the left, the control on the right.
private struct SettingRow<Control: View>: View {
    let title: LocalizedStringKey
    let symbol: String
    @ViewBuilder let control: Control

    init(_ title: LocalizedStringKey, symbol: String, @ViewBuilder control: () -> Control) {
        self.title = title; self.symbol = symbol; self.control = control()
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).foregroundStyle(.secondary).frame(width: 22)
            Text(title).lineLimit(1).minimumScaleFactor(0.8).layoutPriority(1)
            Spacer(minLength: 8)
            control.labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
        .frame(minHeight: 34)
    }
}
