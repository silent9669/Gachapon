// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import SwiftUI

/// Optimize: measures a game's recent play sessions from their logs, then sets it to the setup that
/// played best on this Mac and installs what that needs, with one button.
struct OptimizeSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let game: LauncherGame
    @State private var mac = MacProfile.current()
    @State private var advice: GameSetupAdvice?
    @State private var measuring: (done: Int, total: Int)?
    @State private var goal = OptimizeGoal.frameRate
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

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                GameAvatar(game: game, art: model.gameArt[game.id], size: 44)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Optimize").font(.title2.weight(.semibold))
                    Text(game.name).foregroundStyle(.secondary)
                }
            }
                .padding(.horizontal, 24)
                .padding(.top, 20)
            Form {
                if let advice {
                    Section {
                        Picker("Priority", selection: $goal) {
                            Text("Frame rate").tag(OptimizeGoal.frameRate)
                            Text("Image quality").tag(OptimizeGoal.quality)
                        }
                        .pickerStyle(.segmented)
                        if !overlays.isEmpty {
                            Toggle(isOn: $closesOverlays) {
                                Text("Close \(overlays.map(\.name).formatted(.list(type: .and))) while playing",
                                    comment: "Optimize option; the argument is a list of apps that keep a window over the game")
                            }
                        }
                    }
                    section(advice)
                    if enablesGameMode {
                        Section { LabeledContent("Game Mode") { Text(RuntimeSetupSheet.change(String(localized: "Off"), String(localized: "On"))) } }
                    }
                    if !updates.isEmpty {
                        Section("Updates") {
                            ForEach(updates) { row in LabeledContent(row.kindName, value: DependencyText.name(row)) }
                        }
                    }
                } else {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        if let measuring, measuring.total > 1 {
                            Text("\(String(localized: "Measuring your recent sessions…")) (\(measuring.done + 1)/\(measuring.total))",
                                comment: "Setup progress; the arguments are the item and its step of total")
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Measuring your recent sessions…").foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .buttonBorderShape(.capsule)
            HStack {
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
                        if let advice { model.applyOptimization([(game, chosen(advice))]) }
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
        .frame(width: 520, height: 560)
        .task {
            await model.measurePlayedSessions(of: game.id) { done, total in measuring = (done, total) }
            goal = model.optimizeGoal
            if model.playBoost.settings.closeOverlays != true { overlays = model.playBoost.overlayApps() }
            advice = model.setupAdvice(for: game.id, mac: mac)
        }
        .onChange(of: goal) {
            model.optimizeGoal = goal
            skipped = []
            if advice != nil { advice = model.setupAdvice(for: game.id, mac: mac) }
        }
    }

    /// The advice without the changes the player switched off.
    private func chosen(_ advice: GameSetupAdvice) -> GameSetupAdvice {
        var settings = advice.settings
        let kept = advice.changes.enumerated().filter { index, change in
            guard skipped.contains(index) else { return true }
            change.revert(&settings)
            if case .gameGraphics = change { settings.inGameOptions = model.launchSettings(for: game.id).inGameOptions }
            return false
        }
        return GameSetupAdvice(settings: settings, changes: kept.map(\.element), trying: advice.trying)
    }

    /// The game's measured frame rate per setup, the recommended one ticked, and what changes.
    private func section(_ advice: GameSetupAdvice) -> some View {
        let measured = model.measuredSetups(for: game.id)
        let chosen = GameSetupAdvisor.setup(of: advice.settings, game: game.id)
        return Section {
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
        }
    }
}
