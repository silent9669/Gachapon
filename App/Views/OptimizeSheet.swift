// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Launch
import RuntimeManager
import SwiftUI

/// Optimize: measures a game's recent play sessions from their logs, then sets it to the setup that
/// played best on this Mac, or to a preset, and shows every setting that changes before it applies.
struct OptimizeSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let game: LauncherGame
    @State private var mac = MacProfile.current()
    @State private var advice: GameSetupAdvice?
    @State private var measuring: (done: Int, total: Int)?
    @State private var preset = OptimizePreset.automatic
    /// Changes the player switched off, by position.
    @State private var skipped: Set<Int> = []
    @State private var overlays: [OverlayApp] = []
    @State private var closesOverlays = true

    private var updates: [AppModel.RuntimeRow] {
        model.availableRuntimeUpdates.compactMap { id in model.rows.first { $0.id == id } }
    }
    private var enablesGameMode: Bool { !model.gameModeEnabled && advice?.settings.discordDetection == false }
    private var needsSetup: Bool { model.runtimeSetupPlan(for: game.id) != nil }
    private var current: Bool {
        advice?.changes.isEmpty != false && updates.isEmpty && !enablesGameMode && !needsSetup && overlays.isEmpty
    }

    private var kind: GameGraphicsRequest.Settings { LaunchResolver.gameGraphicsSettings(game.id) ?? .screenOnly }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                GameAvatar(game: game, art: model.gameArt[game.id], size: 44)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Optimize").font(.title2.weight(.semibold))
                    Text(game.name).foregroundStyle(.secondary)
                }
                Spacer()
                if advice != nil, let pace = model.currentPace(game.id) {
                    Text("\(Int(pace.rounded())) FPS")
                        .font(.title.weight(.bold)).monospacedDigit()
                        .foregroundStyle(pace < GameSetupAdvisor.steadyThreshold ? .orange : .primary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            if let advice {
                presets
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                HStack(alignment: .top, spacing: 0) {
                    Form {
                        changes(advice)
                        measuredSetups(advice)
                    }
                    .formStyle(.grouped)
        .toggleStyle(.mgSwitch)
                    if model.inGameGraphics[game.id]?.now != nil {
                        Form { inGameGraphics(advice) }
                            .formStyle(.grouped)
        .toggleStyle(.mgSwitch)
                            .frame(width: 370)
                    }
                }
            } else {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    if let measuring, measuring.total > 1 {
                        Text("\(String(localized: "Measuring your recent sessions…")) (\(measuring.done + 1)/\(measuring.total))",
                            comment: "Setup progress; the arguments are the item and its step of total")
                    } else {
                        Text("Measuring your recent sessions…")
                    }
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            HStack {
                if model.optimizeUndo(for: game.id) != nil {
                    Button("Undo Optimize", systemImage: "arrow.uturn.backward") { model.undoOptimization(game.id); dismiss() }
                        .buttonStyle(.mgSecondary)
                }
                Spacer()
                if advice != nil && current {
                    Button("Done") { dismiss() }
                        .buttonStyle(.mgSecondary)
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Cancel", role: .cancel) { dismiss() }
                        .buttonStyle(.mgSecondary)
                        .keyboardShortcut(.cancelAction)
                    // The sheet closes first so Apple's terms, when needed, can take its place.
                    Button("Apply") {
                        if closesOverlays && !overlays.isEmpty { model.playBoost.settings.closeOverlays = true }
                        if let advice {
                            model.setOptimizePreset(preset, for: game.id)
                            model.applyOptimization([(game, chosen(advice))])
                        }
                        dismiss()
                    }
                    .buttonStyle(.mgPrimary)
                    .keyboardShortcut(.defaultAction)
                    .disabled(advice == nil)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .frame(width: 820, height: 600)
        .presentationPreventsAppTermination(false)
        .task(id: model.gameRecord(game.id)?.installPath) {
            async let graphics: Void = model.refreshInGameGraphics(game.id)
            // A session being measured since the start counts too.
            await model.missedSessionsTask?.value
            await model.measurePlayedSessions(of: game.id) { done, total in measuring = (done, total) }
            await graphics
            if model.playBoost.settings.closeOverlays != true { overlays = model.playBoost.overlayApps() }
            preset = model.optimizePreset(for: game.id, mac: mac)
            advice = model.setupAdvice(for: game.id, preset: preset, mac: mac)
        }
    }

    /// The presets, each with the frame rate of past sessions that ran exactly like it.
    private var presets: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                ForEach(OptimizePreset.allCases, id: \.self) { item in
                    let settings = model.setupAdvice(for: game.id, preset: item, mac: mac).settings
                    let (title, symbol) = Self.describe(item)
                    Button { choose(item) } label: {
                        VStack(spacing: 4) {
                            Image(systemName: symbol).font(.title2).frame(height: 28)
                            Text(title).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                            Group {
                                if let fps = model.measured(for: game.id, settings: settings)?.fps {
                                    Text("\(Int(fps.rounded())) FPS")
                                } else {
                                    Text(verbatim: "–")
                                }
                            }
                            .font(.caption).monospacedDigit().opacity(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .contentShape(.rect(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.mgPlain)
                    .foregroundStyle(item == preset ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                    .glassEffect(item == preset ? .regular.tint(.accentColor).interactive() : .regular.interactive(),
                        in: .rect(cornerRadius: 18, style: .continuous))
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(item == preset ? [.isButton, .isSelected] : .isButton)
                    .gamepadTarget("preset-\(item.rawValue)") { choose(item) }
                }
            }
        }
    }

    private func choose(_ item: OptimizePreset) {
        preset = item
        skipped = []
        advice = model.setupAdvice(for: game.id, preset: item, mac: mac)
    }

    private static func describe(_ preset: OptimizePreset) -> (LocalizedStringKey, String) {
        switch preset {
        case .automatic: ("Automatic", "wand.and.sparkles")
        case .frameRate: ("Frame rate", "gauge.with.dots.needle.67percent")
        case .balanced: ("Balanced", "circle.lefthalf.filled")
        case .quality: ("Image quality", "photo")
        case .battery: ("Battery", "battery.75percent")
        }
    }

    /// The game's measured frame rate per setup, the recommended one ticked.
    private func measuredSetups(_ advice: GameSetupAdvice) -> some View {
        let measured = model.measuredSetups(for: game.id)
        let chosen = GameSetupAdvisor.setup(of: self.chosen(advice).settings, game: game.id)
        return Section("Graphics") {
            ForEach(GameSetupAdvisor.setups(for: game.id), id: \.self) { setup in
                LabeledContent {
                    HStack(spacing: 8) {
                        if let fps = measured[setup] { Text("\(Int(fps.rounded())) FPS").monospacedDigit() } else { Text(verbatim: "–") }
                        Image(systemName: "checkmark").foregroundStyle(.tint).opacity(setup == chosen ? 1 : 0)
                    }
                } label: {
                    Text(verbatim: RuntimeSetupSheet.name(setup))
                }
            }
        }
    }

    @ViewBuilder private func changes(_ advice: GameSetupAdvice) -> some View {
        if !advice.changes.isEmpty || enablesGameMode || !overlays.isEmpty {
            Section("Settings") {
                ForEach(Array(advice.changes.enumerated()), id: \.offset) { index, change in
                    let (label, from, to) = RuntimeSetupSheet.describe(change)
                    Toggle(isOn: Binding(get: { !skipped.contains(index) }, set: { if $0 { skipped.remove(index) } else { skipped.insert(index) } })) {
                        HStack {
                            Text(label)
                            Spacer()
                            Text(RuntimeSetupSheet.change(from, to)).monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                }
                if enablesGameMode {
                    LabeledContent("Game Mode") { Text(RuntimeSetupSheet.change(String(localized: "Off"), String(localized: "On"))) }
                }
                if !overlays.isEmpty {
                    Toggle(isOn: $closesOverlays) {
                        Text("Close \(overlays.map(\.name).formatted(.list(type: .and))) while playing",
                            comment: "Optimize option; the argument is a list of apps that keep a window over the game")
                    }
                }
            }
        }
        if !updates.isEmpty {
            Section("Updates") {
                ForEach(updates) { row in LabeledContent(row.kindName, value: DependencyText.name(row)) }
            }
        }
    }

    /// Every entry of the game's own menu, now and at the next launch.
    @ViewBuilder private func inGameGraphics(_ advice: GameSetupAdvice) -> some View {
        if let now = model.inGameGraphics[game.id]?.now, let next = model.graphicsDetails(for: game.id, settings: chosen(advice).settings) {
            Section("In-game graphics") {
                ForEach(InGameGraphicsText.rows(kind).filter { now[$0.id] != nil }, id: \.id) { id, title in
                    let from = now[id] ?? 0, to = next[id] ?? from
                    LabeledContent {
                        Text(from == to ? InGameGraphicsText.name(kind, id, from)
                            : RuntimeSetupSheet.change(InGameGraphicsText.name(kind, id, from), InGameGraphicsText.name(kind, id, to)))
                            .foregroundStyle(from == to ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
                            .monospacedDigit()
                    } label: {
                        Text(title)
                    }
                }
            }
        }
    }

    /// The advice without the changes the player switched off.
    private func chosen(_ advice: GameSetupAdvice) -> GameSetupAdvice {
        var settings = advice.settings
        let kept = advice.changes.enumerated().filter { index, change in
            guard skipped.contains(index) else { return true }
            change.revert(&settings)
            return false
        }
        return GameSetupAdvice(settings: settings, changes: kept.map(\.element), trying: advice.trying)
    }
}
