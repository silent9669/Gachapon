// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import RuntimeManager
import SwiftUI

/// Sets a game up for this Mac: the settings that play smoothest here, Game Mode, dependency
/// updates and what the game still needs, all applied with one button. It can run again any time.
struct RuntimeSetupSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let game: LauncherGame
    /// Opens the Dependencies panel for people who want to pick versions themselves.
    var chooseManually: (() -> Void)?
    @State private var mac = MacProfile.current()
    @State private var advice: GameSetupAdvice?

    private var plan: RuntimeSetupPlan? { model.runtimeSetupPlan(for: game.id) }
    private var updates: [AppModel.RuntimeRow] {
        model.availableRuntimeUpdates.compactMap { id in model.rows.first { $0.id == id } }
    }
    private var enablesGameMode: Bool { !model.gameModeEnabled && advice?.settings.discordDetection == false }
    /// Nothing to apply: the settings already match and every dependency is current.
    private var current: Bool { plan == nil && updates.isEmpty && advice?.changes.isEmpty != false && !enablesGameMode }
    /// No plan can mean everything is installed, or that the runtime list isn't readable yet.
    private var ready: Bool { current && !model.missingComponents(for: game.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Set Up \(game.name)", comment: "Runtime setup sheet title; the argument is the game's name")
                    .font(.title2.weight(.semibold))
                Text("\(game.name) is a Windows game. Gachapon runs it with these compatibility components, matched to the game's settings.",
                     comment: "Runtime setup sheet explanation; the argument is the game's name")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            Form {
                Section("This Mac") {
                    LabeledContent("Chip", value: mac.name.isEmpty ? String(localized: "Apple silicon") : mac.name)
                    LabeledContent("Memory", value: Measurement(value: Double(mac.memoryGB), unit: UnitInformationStorage.gigabytes)
                        .formatted(.measurement(width: .abbreviated, usage: .asProvided)))
                    if let hz = model.refreshRate(for: game.id) {
                        LabeledContent("Display", value: String(localized: "\(Int(hz.rounded())) Hz"))
                    }
                    if mac.lowPowerMode { LabeledContent("Low Power Mode", value: String(localized: "On")) }
                }
                if let advice, !advice.changes.isEmpty || enablesGameMode {
                    Section {
                        ForEach(Array(advice.changes.enumerated()), id: \.offset) { _, change in
                            let (label, from, to) = Self.describe(change)
                            LabeledContent(label) { Text(Self.change(from, to)).monospacedDigit() }
                        }
                        if enablesGameMode {
                            LabeledContent("Game Mode") { Text(Self.change(String(localized: "Off"), String(localized: "On"))) }
                        }
                    } header: {
                        Text("Recommended")
                    } footer: {
                        Text("Game Mode works only while the game is fullscreen.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if !updates.isEmpty {
                    Section("Updates") {
                        ForEach(updates) { row in LabeledContent(row.kindName, value: DependencyText.name(row)) }
                    }
                }
                if let plan {
                    Section {
                        ForEach(plan.items) { item in
                            LabeledContent(item.name) {
                                if let size = item.size { Text(size.formatted(.byteCount(style: .file))).monospacedDigit() }
                            }
                        }
                    } footer: {
                        if plan.needsAppleTerms {
                            Text("D3DMetal is Apple software. You'll be asked to accept Apple's license terms before it downloads.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if let total = plan.totalSize, plan.items.count > 1 {
                        Section {
                            LabeledContent("Download") {
                                Text(total.formatted(.byteCount(style: .file))).monospacedDigit()
                            }
                        }
                    }
                } else if ready {
                    Section {
                        Label("\(game.name) is set up for this Mac.", systemImage: "checkmark.circle.fill")
                    }
                } else if model.missingComponents(for: game.id) {
                    Section {
                        Label("Gachapon can't tell yet what \(game.name) needs. Choose the runtimes manually, or try again in a moment.",
                              systemImage: "exclamationmark.triangle.fill")
                    }
                }
            }
            .formStyle(.grouped)
            ViewThatFits(in: .horizontal) {
                HStack {
                    manualButton
                    Spacer()
                    sheetButtons
                }
                VStack(alignment: .trailing, spacing: 12) {
                    manualButton
                    HStack { sheetButtons }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .frame(width: 500)
        .onAppear { if advice == nil { advice = model.setupAdvice(for: game.id, mac: mac) } }
    }

    static func describe(_ change: GameSetupAdvice.Change) -> (LocalizedStringKey, String, String) {
        let limit = { (value: Int?) in value.map { $0.formatted() } ?? String(localized: "Off") }
        let onOff = { (value: Bool) in value ? String(localized: "On") : String(localized: "Off") }
        switch change {
        case .graphics(let from, let to): return ("Graphics", name(from), name(to))
        case .frameLimit(let from, let to): return ("Frame limit", limit(from), limit(to))
        case .retina(let from, let to): return ("Retina resolution", onOff(from), onOff(to))
        case .unlock(let from, let to): return ("Unlock frame rate", onOff(from), onOff(to))
        case .gameGraphics(let from, let to):
            let level = { (value: GameGraphicsLevel?) in value.map(GameSettingsSections.name(of:)) ?? String(localized: "Game's own") }
            return ("In-game graphics", level(from), level(to))
        case .customGraphics(_, _, let to):
            return ("In-game graphics", String(localized: "Custom"), to.map(GameSettingsSections.name(of:)) ?? String(localized: "Game's own"))
        case .upscaler(let from, let to):
            let key = ZenlessGraphics.Entry.upscaler.rawValue
            let name = { (values: [String: Int]) in values[key].map { InGameGraphicsText.name(.zenless, key, $0) } ?? String(localized: "Game's own") }
            return ("Super resolution", name(from), name(to))
        case .fullscreen(let from, let to):
            let mode = { (value: Bool?) in value.map(onOff) ?? String(localized: "Game's own") }
            return ("Fullscreen", mode(from), mode(to))
        case .resolution(let from, let to):
            let share = { (value: Int?) in value?.formatted(.percent) ?? String(localized: "Game's own") }
            return ("Resolution", share(from), share(to))
        }
    }

    static func change(_ from: String, _ to: String) -> String {
        String(localized: "\(from) → \(to)", comment: "A setting's current and recommended value")
    }

    static func name(_ setup: GraphicsSetup) -> String {
        switch (setup.backend, setup.directX12) {
        case (.d3dmetal, true): String(localized: "D3DMetal DX12", comment: "Graphics backend name with ZZZ's DirectX 12 renderer")
        case (.d3dmetal, false): String(localized: "D3DMetal", comment: "Graphics backend name; usually not translated")
        case (.dxmt, _): String(localized: "DXMT", comment: "Graphics backend name; usually not translated")
        }
    }

    @ViewBuilder private var manualButton: some View {
        if let chooseManually {
            Button("Choose Manually…") {
                dismiss()
                chooseManually()
            }
            .buttonStyle(.mgSecondary)
        }
    }

    @ViewBuilder private var sheetButtons: some View {
        if current {
            if ready {
                Button("Done") { dismiss() }
                    .buttonStyle(.mgSecondary)
                    .keyboardShortcut(.defaultAction)
            } else {
                Button("Close") { dismiss() }
                    .buttonStyle(.mgSecondary)
                    .keyboardShortcut(.defaultAction)
            }
        } else {
            Button("Cancel", role: .cancel) { dismiss() }
                .buttonStyle(.mgSecondary)
                .keyboardShortcut(.cancelAction)
            // The sheet closes first so Apple's terms, when needed, can take its place.
            Button(plan != nil && updates.isEmpty && advice?.changes.isEmpty != false && !enablesGameMode ? "Install" : "Apply") {
                if let advice { model.applySetup(for: game.id, advice: advice) } else { model.installRecommended(for: game.id) }
                dismiss()
            }
            .buttonStyle(.mgPrimary)
            .keyboardShortcut(.defaultAction)
        }
    }
}
