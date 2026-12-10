// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Launch
import LauncherCore
import SwiftUI

/// How games run, on one page of glass cards: graphics shared by every game, the game
/// session (Game Mode, controller) and what the Mac does while a game is open.
struct PlaySettingsView: View {
    @Environment(AppModel.self) private var model

    private var reference: LauncherGame? {
        model.visibleGames.first { model.gameRecord($0.id) != nil } ?? model.visibleGames.first
    }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            if let reference {
                SettingsCard("Graphics", symbol: "cpu") {
                    GameSettingsSections(game: reference, applyToAll: true)
                }
                .frame(maxWidth: .infinity)
            }
            VStack(spacing: 16) {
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
                    }
                }
                WhilePlayingCard(boost: model.playBoost)
            }
            .frame(width: 420)
        }
        .padding(20)
        .frame(maxWidth: 1180, maxHeight: .infinity, alignment: .top)
        .frame(maxWidth: .infinity)
        .pageBackground()
        .themedSurface()
        .navigationTitle("Play Settings")
    }
}

/// Keep awake, hide other apps and the user's own Shortcuts (such as Set Focus) around play.
private struct WhilePlayingCard: View {
    @Bindable var boost: PlayBoost

    var body: some View {
        SettingsCard("While Playing", symbol: "moon.stars") {
            SettingRow("Keep Mac awake", symbol: "sun.max") { Toggle("Keep Mac awake", isOn: $boost.settings.keepAwake) }
            SettingRow("Hide other apps", symbol: "eye.slash") { Toggle("Hide other apps", isOn: $boost.settings.hideOtherApps) }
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
        .frame(maxWidth: .infinity, alignment: .topLeading)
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
            Text(title)
            Spacer(minLength: 8)
            control.labelsHidden().toggleStyle(.switch)
        }
        .frame(minHeight: 32)
    }
}
