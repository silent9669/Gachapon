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
    /// Opens a game's setup sheet, which lists what it needs and asks for Apple's terms when they apply.
    let setUp: (String) -> Void

    var body: some View {
        VStack(spacing: 16) {
            // Mac-wide options shared by every game; each game's launch settings live in its tile below.
            HStack(alignment: .top, spacing: 16) {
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
            PerGameCard(setUp: setUp)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .pageBackground()
        .themedSurface()
        .navigationTitle("Play Settings")
    }
}

/// One tile per game: its graphics and frame rate, what it still needs, and its own launch settings behind a click.
private struct PerGameCard: View {
    @Environment(AppModel.self) private var model
    let setUp: (String) -> Void
    @State private var editing: LauncherGame?

    private func summary(_ game: LauncherGame, _ settings: LaunchSettings) -> String {
        var parts = [settings.backend == .d3dmetal ? "D3DMetal" : "DXMT"]
        if model.genshinFpsUnlock(for: game.id) { parts.append("\(model.genshinFpsTarget(for: game.id)) FPS") }
        else if settings.unlockFPS { parts.append("\(settings.unlockTarget) FPS") }
        else if let limit = settings.frameLimit { parts.append("\(limit) FPS") }
        if settings.directX12 { parts.append("DirectX 12") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        SettingsCard("Games", symbol: "gamecontroller.fill") {
            HStack(spacing: 16) {
                ForEach(model.visibleGames) { game in
                    VStack(spacing: 10) {
                        Button { editing = game } label: {
                            VStack(spacing: 10) {
                                GameAvatar(game: game, art: model.gameArt[game.id], size: 56)
                                Text(game.name).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                                Text(verbatim: summary(game, model.launchSettings(for: game.id)))
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .help("Game Settings")
                        GameSetupStatus(game: game, setUp: setUp)
                            .frame(height: 30)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20, style: .continuous))
                }
            }
            .frame(maxHeight: .infinity)
        }
        .overlay(alignment: .topTrailing) {
            if model.canSetUpAll {
                Button("Set Up All") { model.setUpAllRuntimes() }
                    .buttonStyle(.glassProminent)
                    .controlSize(.small)
                    .padding(14)
            }
        }
        .sheet(item: $editing) { game in
            VStack(alignment: .trailing, spacing: 12) {
                GameSettingsSections(game: game)
                Button("Done") { editing = nil }.keyboardShortcut(.defaultAction)
            }
            .padding(20)
            .frame(width: 460)
        }
    }
}

/// Install… for a game not installed yet, Ready, Set Up… with what's missing, or setup progress with Cancel.
private struct GameSetupStatus: View {
    @Environment(AppModel.self) private var model
    let game: LauncherGame
    let setUp: (String) -> Void

    var body: some View {
        let plan = model.runtimeSetupPlan(for: game.id)
        if case .installing(let item, let step, let total, let fraction) = model.runtimeSetupProgress[game.id] {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Group {
                        if let fraction { ProgressView(value: fraction) } else { ProgressView().controlSize(.small) }
                    }
                    Text("\(item) (\(step)/\(total))", comment: "Setup progress; the arguments are the item and its step of total")
                        .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                Button("Cancel") { model.cancelRuntimeSetup(for: game.id) }
                    .buttonStyle(.glass)
                    .controlSize(.small)
            }
        } else if model.gameRecord(game.id) == nil {
            // Not installed yet: setup starts with the install guide, which also sets up what it needs.
            Button("Install…") { setUp(game.id) }
                .buttonStyle(.glassProminent)
                .controlSize(.small)
        } else if let plan, !plan.items.isEmpty {
            Button("Set Up…") { setUp(game.id) }
                .buttonStyle(.glassProminent)
                .controlSize(.small)
                .help(plan.totalSize.map { Text("About \(ByteSize.text($0)) to download", comment: "Download size in a game setup row's subtitle; the argument is a size") } ?? Text("Set Up…"))
        } else if model.missingComponents(for: game.id) {
            Label("Not installed", systemImage: "exclamationmark.circle.fill")
                .labelStyle(TintedIconLabelStyle(tint: .orange))
                .font(.caption)
        } else {
            Label("Ready", systemImage: "checkmark.circle.fill")
                .labelStyle(TintedIconLabelStyle(tint: .green))
                .font(.caption)
        }
    }
}

/// Keep awake, hide other apps and the user's own Shortcuts (such as Set Focus) around play.
private struct WhilePlayingCard: View {
    @Bindable var boost: PlayBoost
    @Environment(AppModel.self) private var model
    @AppStorage("discordPresence") private var discordOn = false
    @AppStorage("discordApplicationID") private var discordID = ""

    var body: some View {
        SettingsCard("While Playing", symbol: "moon.stars") {
            SettingRow("Keep Mac awake", symbol: "sun.max") { Toggle("Keep Mac awake", isOn: $boost.settings.keepAwake) }
            SettingRow("Hide other apps", symbol: "eye.slash") { Toggle("Hide other apps", isOn: $boost.settings.hideOtherApps) }
            SettingRow("Hide Gachapon", symbol: "macwindow") {
                Toggle("Hide Gachapon", isOn: Binding(get: { boost.settings.hideLauncher ?? false }, set: { boost.settings.hideLauncher = $0 }))
            }
            SettingRow("When a game starts", symbol: "play.circle") { shortcutPicker("When a game starts", selection: $boost.settings.startShortcut) }
            SettingRow("When the game quits", symbol: "stop.circle") { shortcutPicker("When the game quits", selection: $boost.settings.endShortcut) }
            SettingRow("Discord status", symbol: "bubble.left.and.text.bubble.right") {
                HStack(spacing: 8) {
                    TextField("Application ID", text: $discordID)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 150)
                        .help("Create an application at discord.com/developers, name it after the game, and paste its Application ID")
                    Toggle("Discord status", isOn: $discordOn).disabled(discordID.isEmpty)
                        .onChange(of: discordOn) { model.discordPresence.refresh() }
                        .onChange(of: discordID) { model.discordPresence.refresh() }
                }
            }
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
