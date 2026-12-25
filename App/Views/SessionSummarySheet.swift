// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import SwiftUI

/// Shown when a game quits: the time played at once, then the measured frame rate and what to do about it.
struct SessionSummarySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let game: LauncherGame
    let summary: SessionSummary
    let optimize: () -> Void

    private var undo: OptimizeUndo? { model.optimizeUndo(for: game.id) }
    private var covered: Bool { summary.sample?.direct.map { $0 < 0.5 } ?? false }
    private var slow: Bool { (summary.sample?.pace ?? .infinity) < GameSetupAdvisor.steadyThreshold && summary.sample?.heldLow != true }
    /// The last Optimize made this game slower.
    private var worse: Bool {
        guard let before = undo?.pace, let pace = summary.sample?.pace else { return false }
        return pace < before * 0.95 && summary.sample?.heldLow != true
    }

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 8) {
                GameAvatar(game: game, art: model.gameArt[game.id], size: 64)
                Text(game.name).font(.title2.weight(.semibold))
            }
            HStack(spacing: 12) {
                tile("Played", Text(Duration.seconds(summary.seconds).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))))
                if summary.measuring {
                    ProgressView().controlSize(.small).frame(maxWidth: .infinity)
                } else if let sample = summary.sample {
                    tile("Average", fps(sample.fps))
                    if let low = sample.low { tile("Dips", fps(low)) }
                }
            }
            .frame(minHeight: 64)
            if let before = undo?.pace, let pace = summary.sample?.pace {
                Label {
                    Text("\(Int(before.rounded())) → \(Int(pace.rounded())) FPS", comment: "Frame rate before and after Optimize").monospacedDigit()
                } icon: {
                    Image(systemName: "wand.and.sparkles").foregroundStyle(worse ? .orange : .green)
                }
            }
            if covered, model.playBoost.settings.closeOverlays != true {
                HStack {
                    Label("Apps were open over the game", systemImage: "square.stack.3d.up.fill")
                        .labelStyle(TintedIconLabelStyle(tint: .orange))
                    Spacer()
                    Button("Close Next Time") { model.playBoost.settings.closeOverlays = true }
                        .buttonStyle(.mgSecondary)
                }
            }
            HStack {
                if undo != nil, worse {
                    Button("Undo Optimize") { model.undoOptimization(game.id); dismiss() }.buttonStyle(.mgSecondary)
                } else if slow {
                    Button("Optimize", systemImage: "wand.and.sparkles") { dismiss(); optimize() }.buttonStyle(.mgSecondary)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.mgPrimary)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 440)
        .motionAnimation(.smooth(duration: 0.25), value: summary)
        // It opens by itself after a session, so it must not hold up quitting or an update on quit.
        .presentationPreventsAppTermination(false)
    }

    private func fps(_ value: Double) -> Text { Text("\(Int(value.rounded())) FPS") }

    private func tile(_ title: LocalizedStringKey, _ value: Text) -> some View {
        VStack(spacing: 2) {
            value.font(.title3.weight(.bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
