// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import SwiftUI

/// Optimize: measures recent play sessions from their logs, then sets every installed game to the
/// setup that played best on this Mac and installs what that needs, with one button.
struct OptimizeSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var mac = MacProfile.current()
    @State private var advice: [(game: LauncherGame, advice: GameSetupAdvice)]?
    @State private var measuring: (done: Int, total: Int)?
    @State private var goal = OptimizeGoal.frameRate
    /// Changes the player switched off, as "game/position".
    @State private var skipped: Set<String> = []
    @State private var overlays: [OverlayApp] = []
    @State private var closesOverlays = true

    private var updates: [AppModel.RuntimeRow] {
        model.availableRuntimeUpdates.compactMap { id in model.rows.first { $0.id == id } }
    }
    private var enablesGameMode: Bool { !model.gameModeEnabled && advice?.contains { !$0.advice.settings.discordDetection } == true }
    private var needsSetup: Bool { advice?.contains { model.runtimeSetupPlan(for: $0.game.id) != nil } == true }
    private var current: Bool {
        advice?.allSatisfy { $0.advice.changes.isEmpty } != false && updates.isEmpty && !enablesGameMode && !needsSetup && overlays.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Optimize").font(.title2.weight(.semibold))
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
                    ForEach(advice, id: \.game.id) { item in section(item.game, item.advice) }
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
                        if let advice { model.applyOptimization(chosen(advice)) }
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
        .frame(width: 520, height: 600)
        .task {
            await model.measurePlayedSessions { done, total in measuring = (done, total) }
            goal = model.optimizeGoal
            if model.playBoost.settings.closeOverlays != true { overlays = model.playBoost.overlayApps() }
            advice = model.optimizationAdvice(mac: mac)
        }
        .onChange(of: goal) {
            model.optimizeGoal = goal
            skipped = []
            if advice != nil { advice = model.optimizationAdvice(mac: mac) }
        }
    }

    /// The advice without the changes the player switched off.
    private func chosen(_ advice: [(game: LauncherGame, advice: GameSetupAdvice)]) -> [(game: LauncherGame, advice: GameSetupAdvice)] {
        advice.map { item in
            var settings = item.advice.settings
            let kept = item.advice.changes.enumerated().filter { index, change in
                guard skipped.contains("\(item.game.id)/\(index)") else { return true }
                change.revert(&settings)
                return false
            }
            return (item.game, GameSetupAdvice(settings: settings, changes: kept.map(\.element), trying: item.advice.trying))
        }
    }

    /// The game's measured frame rate per setup, the recommended one ticked, and what changes.
    private func section(_ game: LauncherGame, _ advice: GameSetupAdvice) -> some View {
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
                let (label, from, to) = RuntimeSetupSheet.describe(change), id = "\(game.id)/\(index)"
                Toggle(isOn: Binding(get: { !skipped.contains(id) }, set: { if $0 { skipped.remove(id) } else { skipped.insert(id) } })) {
                    HStack {
                        Text(label)
                        Spacer()
                        Text(RuntimeSetupSheet.change(from, to)).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text(game.name)
        }
    }
}
