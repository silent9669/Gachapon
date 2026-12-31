// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Launch
import LauncherCore
import RuntimeManager
import SwiftUI

/// How games run, on one page: a poster per game with its graphics, measured frame rate and
/// setup, then the options every game shares and what the Mac does while a game is open.
struct PlaySettingsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("discordPresence") private var discordOn = true
    let images: ArtImageCache
    /// Opens a game's setup sheet, which lists what it needs and asks for Apple's terms when they apply.
    let setUp: (String) -> Void

    var body: some View {
        VStack(spacing: 16) {
            PerGameCard(images: images, setUp: setUp)
            // Mac-wide options shared by every game; each game's launch settings live in its poster above.
            HStack(alignment: .top, spacing: 16) {
                SettingsCard("Game", symbol: "gamecontroller") {
                    SettingRow("Game Mode for games", symbol: "bolt.fill") {
                        Toggle("Game Mode for games", isOn: Binding(get: { model.gameModeEnabled }, set: { model.gameModeEnabled = $0 }))
                    }
                    SettingRow("Controller", symbol: "logo.playstation") {
                        GlassPicker("Controller", selection: Binding(get: { model.controllerMode }, set: { model.controllerMode = $0 }),
                            options: [ControllerMode.automatic, .playStation, .xbox].map { ($0, $0.optionTitle) })
                    }
                    SettingRow("Discord status", symbol: "bubble.left.and.text.bubble.right") {
                        Toggle("Discord status", isOn: $discordOn)
                            .onChange(of: discordOn) { model.discordPresence.refresh() }
                    }
                    SettingRow("Save session logs", symbol: "doc.text") {
                        Toggle("Save session logs", isOn: Binding(get: { model.sessionLogsEnabled }, set: { model.sessionLogsEnabled = $0 }))
                    }
                }
                PlayActionCards(boost: model.playBoost)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .pageBackground()
        .themedSurface()
        .navigationTitle("Play Settings")
    }
}

/// One poster per game: its graphics and frame rate, what it still needs, and its own launch settings behind a click.
private struct PerGameCard: View {
    @Environment(AppModel.self) private var model
    let images: ArtImageCache
    let setUp: (String) -> Void
    @State private var editing: LauncherGame?
    @State private var optimizing: LauncherGame?

    private var artURLs: [URL] {
        model.visibleGames.compactMap { model.gameArt[$0.id]?.backgrounds.first { $0.image != nil }?.image }
    }

    var body: some View {
        SettingsCard("Games", symbol: "gamecontroller.fill") {
            HStack(spacing: 12) {
                ForEach(model.visibleGames) { game in
                    let url = model.gameArt[game.id]?.backgrounds.first { $0.image != nil }?.image
                    GamePoster(game: game, art: images.image(url), focus: images.focus(url),
                        setUp: setUp, optimize: { optimizing = game }) { editing = game }
                }
            }
            .frame(minHeight: 150, maxHeight: .infinity)
        }
        .task(id: artURLs) { images.warm(artURLs, portrait: true) }
        .sheet(item: $optimizing) { OptimizeSheet(game: $0) }
        #if DEBUG
        .task {
            let debugGame = model.visibleGames.first { $0.id == UserDefaults.standard.string(forKey: "GachaponDebugSettingsGame") } ?? model.visibleGames[0]
            switch UserDefaults.standard.string(forKey: "GachaponDebugSheet") {
            case "optimize": optimizing = debugGame
            case "settings": editing = debugGame
            default: break
            }
        }
        #endif
        .sheet(item: $editing) { GameSettingsSheet(game: $0) }
    }
}

/// The game's key art with its name, graphics and measured frame rate over it.
private struct GamePoster: View {
    @Environment(AppModel.self) private var model
    let game: LauncherGame
    let art: NSImage?
    /// Where the character stands in the art, across its width.
    let focus: Double?
    let setUp: (String) -> Void
    let optimize: () -> Void
    let edit: () -> Void
    @State private var hovered = false

    private var limit: Int? {
        let settings = model.launchSettings(for: game.id)
        if model.genshinFpsUnlock(for: game.id) { return model.genshinFpsTarget(for: game.id) }
        return settings.unlockFPS ? settings.unlockTarget : settings.frameLimit
    }

    var body: some View {
        let settings = model.launchSettings(for: game.id), directX12 = model.usesDirectX12(game.id)
        VStack(alignment: .leading, spacing: 8) {
            Button(action: edit) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .top) {
                        GameAvatar(game: game, art: model.gameArt[game.id], size: 40)
                        Spacer(minLength: 4)
                        if let measured = model.performance(for: game.id, backend: settings.backend, directX12: directX12) {
                            frameRate(measured.fps, sessions: measured.sessions)
                        }
                    }
                    Spacer(minLength: 8)
                    Text(game.name).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                    Text(verbatim: [settings.backend == .d3dmetal ? "D3DMetal" : "DXMT", directX12 ? "DirectX 12" : nil,
                        limit.map { "≤ " + String(localized: "\($0) FPS") }].compactMap(\.self).joined(separator: " · "))
                        .font(.caption).opacity(0.85).lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.mgPlain)
            .help("Game Settings")
            .gamepadTarget("play-\(game.id)", action: edit)
            GameSetupStatus(game: game, setUp: setUp, optimize: optimize)
                .frame(height: 28)
        }
        .foregroundStyle(.white)
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // The art sits behind the layout, so its aspect-fill size never moves the text.
        .background {
            ZStack {
                Color.black
                game.tint.opacity(0.6)
                if let art, let focus { PortraitArt(image: art, focus: focus) }
                LinearGradient(colors: [.black.opacity(0.1), .black.opacity(0.8)], startPoint: .top, endPoint: .bottom)
            }
            .accessibilityHidden(true)
            // Clipping hides the overflowing art but keeps it clickable, over the next posters too.
            .allowsHitTesting(false)
        }
        .clipShape(.rect(cornerRadius: 18, style: .continuous))
        // The whole poster opens the settings; its own buttons still win.
        .contentShape(.rect(cornerRadius: 18, style: .continuous))
        .onTapGesture(perform: edit)
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(.white.opacity(hovered ? 0.55 : 0.12), lineWidth: hovered ? 1.5 : 0.5)
                .allowsHitTesting(false)
        }
        .onHover { hovered = $0 }
        .motionAnimation(.easeOut(duration: 0.15), value: hovered)
        // Text over the art is white in either appearance, so its controls stay dark too.
        .environment(\.colorScheme, .dark)
    }

    /// The mean of the last sessions with this setup, orange when it's slow for its limit.
    private func frameRate(_ fps: Double, sessions: Int) -> some View {
        let slow = fps < GameSetupAdvisor.steadyThreshold && fps < 0.9 * Double(limit ?? 60)
        return Label {
            Text("\(Int(fps.rounded())) FPS").monospacedDigit()
        } icon: {
            Image(systemName: "gauge.with.dots.needle.67percent").foregroundStyle(slow ? .orange : .white)
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 8)
        .frame(height: 24)
        .background(.black.opacity(0.5), in: .capsule)
        .help(Text("Sessions measured: \(sessions)"))
    }
}

/// Install… for a game not installed yet, Ready, Set Up… with what's missing, or setup progress with Cancel.
private struct GameSetupStatus: View {
    @Environment(AppModel.self) private var model
    let game: LauncherGame
    let setUp: (String) -> Void
    let optimize: () -> Void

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
                    .buttonStyle(.mgSecondary)
                    .controlSize(.small)
            }
        } else if model.gameRecord(game.id) == nil {
            // Not installed yet: setup starts with the install guide, which also sets up what it needs.
            Button("Install…") { setUp(game.id) }
                .buttonStyle(.mgSecondary)
                .controlSize(.small)
        } else if let plan, !plan.items.isEmpty {
            Button("Set Up…") { setUp(game.id) }
                .buttonStyle(.mgSecondary)
                .controlSize(.small)
                .help(plan.totalSize.map { Text("About \(ByteSize.text($0)) to download", comment: "Download size in a game setup row's subtitle; the argument is a size") } ?? Text("Set Up…"))
        } else if model.missingComponents(for: game.id) {
            Label("Not installed", systemImage: "exclamationmark.circle.fill")
                .labelStyle(TintedIconLabelStyle(tint: .orange))
                .font(.caption)
        } else {
            HStack {
                Label("Ready", systemImage: "checkmark.circle.fill")
                    .labelStyle(TintedIconLabelStyle(tint: .green))
                    .font(.caption)
                Spacer(minLength: 4)
                Button("Optimize", systemImage: "wand.and.sparkles", action: optimize)
                    .buttonStyle(.mgSecondary)
                    .controlSize(.small)
                    .gamepadTarget("optimize-\(game.id)", action: optimize)
            }
        }
    }
}

/// What the Mac does around a game: one card for its start, one for its end.
private struct PlayActionCards: View {
    @Bindable var boost: PlayBoost

    /// Options added later are saved as nil until the player touches them.
    private func option(_ key: WritableKeyPath<PlayBoostSettings, Bool?>, default value: Bool) -> Binding<Bool> {
        Binding(get: { boost.settings[keyPath: key] ?? value }, set: { boost.settings[keyPath: key] = $0 })
    }

    var body: some View {
        SettingsCard("When a game starts", symbol: "play.circle") {
            toggle("Keep Mac awake", symbol: "sun.max", isOn: $boost.settings.keepAwake)
            toggle("Close apps over the game", symbol: "square.stack.3d.up.slash", isOn: option(\.closeOverlays, default: false))
            SettingRow("Quit apps", symbol: "xmark.app") { appsMenu }
            toggle("Hide other apps", symbol: "eye.slash", isOn: $boost.settings.hideOtherApps)
            toggle("Hide Gachapon", symbol: "macwindow", isOn: option(\.hideLauncher, default: false))
        }
        SettingsCard("When the game quits", symbol: "stop.circle") {
            toggle("Show session summary", symbol: "chart.bar.doc.horizontal", isOn: option(\.showSummary, default: true))
            toggle("Reopen closed apps", symbol: "arrow.uturn.backward", isOn: option(\.reopenApps, default: true))
            toggle("Show Gachapon", symbol: "macwindow", isOn: option(\.showLauncher, default: true))
        }
    }

    private func toggle(_ title: LocalizedStringKey, symbol: String, isOn: Binding<Bool>) -> some View {
        SettingRow(title, symbol: symbol) { Toggle(title, isOn: isOn) }
    }

    private var appsMenu: some View {
        let picked = boost.settings.quitApps ?? []
        return GlassDropdown(title: "Quit apps") {
            if picked.isEmpty { Text("None") } else {
                HStack(spacing: -4) {
                    ForEach(picked.prefix(4), id: \.self) { Image(nsImage: NSWorkspace.shared.icon(forFile: $0)).resizable().frame(width: 20, height: 20) }
                }
                if picked.count > 4 { Text(picked.count - 4, format: .number.sign(strategy: .always())) }
            }
        } content: { _ in
            QuitAppsList(boost: boost)
        }
        .accessibilityLabel("Quit apps")
    }
}

/// The open apps, read each time the list appears. It keeps its own state: a popover's content sees
/// a parent's state as it was when the parent last drew, so a list loaded there stayed empty.
struct QuitAppsList: View {
    let boost: PlayBoost
    @State private var apps: [OverlayApp]

    init(boost: PlayBoost) {
        self.boost = boost
        _apps = State(initialValue: boost.openApps())
    }

    var body: some View {
        let picked = boost.settings.quitApps ?? []
        VStack(spacing: 2) {
            if apps.isEmpty {
                Text("No open apps").foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 34)
            }
            ForEach(apps, id: \.url) { app in
                let isOn = picked.contains(app.url.path)
                GlassDropdownRow(icon: NSWorkspace.shared.icon(forFile: app.url.path), name: app.name, isOn: isOn) {
                    UISound.play(isOn ? .off : .on)
                    let others = picked.filter { $0 != app.url.path }
                    boost.settings.quitApps = isOn ? others : others + [app.url.path]
                }
            }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) { _ in refresh() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { _ in refresh() }
    }

    private func refresh() { apps = boost.openApps() }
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
            control.labelsHidden().toggleStyle(.mgSwitch).controlSize(.small)
        }
        .frame(minHeight: 34)
    }
}
