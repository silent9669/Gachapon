// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import RuntimeManager
import SwiftUI

extension GameEngine: @retroactive Identifiable { public var id: String { rawValue } }

/// Shown each time CrossArch or FEX is chosen: what it needs and what isn't known about it.
struct CrossArchSheet: View {
    @Environment(\.dismiss) private var dismiss
    let gameName: String
    let engine: GameEngine
    let confirm: () -> Void
    @State private var isInstalled = false

    static func name(_ engine: GameEngine) -> String {
        switch engine { case .rosetta: "Rosetta"; case .crossArch: "CrossArch"; case .fex: "FEX" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Run \(gameName) with \(Self.name(engine))?", systemImage: "exclamationmark.triangle.fill")
                .labelStyle(TintedIconLabelStyle(tint: .yellow))
                .font(.title3.weight(.semibold))
            Text(engine == .fex ? "Nobody has played \(gameName) with FEX in Gachapon yet." : "\(gameName) ran slower with CrossArch than with Rosetta when we tested it.")
                .font(.callout.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            Text("HoYoverse doesn't support \(Self.name(engine)), and nobody has confirmed how its anti-cheat reacts. Your account could be banned.")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Text(verbatim: CrossArch.name)
                Spacer()
                if isInstalled { Label("Installed", systemImage: "checkmark.circle.fill").labelStyle(TintedIconLabelStyle(tint: .green)) }
                else { Button("Download…") { NSWorkspace.shared.open(CrossArch.downloadPage) }.buttonStyle(.mgSecondary) }
            }
            .padding(12)
            .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12, style: .continuous))
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.buttonStyle(.mgSecondary).keyboardShortcut(.cancelAction)
                Button("Turn On") { confirm(); dismiss() }.buttonStyle(.mgPrimary).disabled(!isInstalled)
            }
        }
        .padding(20)
        .frame(width: 440)
        .task { await check() }
        // Coming back from Finder or the browser.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in Task { await check() } }
    }

    private func check() async {
        isInstalled = await Task.detached { CrossArch.app() != nil }.value
    }
}

#Preview { CrossArchSheet(gameName: "Zenless Zone Zero", engine: .crossArch) {} }
