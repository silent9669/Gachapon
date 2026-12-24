// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Launch
import RuntimeManager
import SwiftUI

/// What the next launch will use, in the window toolbar. A click opens the game's settings.
struct StatChips: View {
    @Environment(AppModel.self) private var model
    @Environment(GamepadInput.self) private var gamepad
    let game: LauncherGame
    @State private var editing = false

    private var installed: Bool {
        switch model.games[game.id]?.status {
        case .installed, .updateAvailable: true
        default: false
        }
    }

    var body: some View {
        let settings = model.launchSettings(for: game.id)
        if installed {
            Button { editing = true } label: {
            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 6) {
                    chip("cpu") { Text(verbatim: settings.backend == .d3dmetal ? "D3DMetal" : "DXMT") }
                    chip("speedometer") {
                        if settings.unlockFPS { Text(settings.unlockTarget, format: .number) }
                        else if let limit = settings.frameLimit { Text(limit, format: .number) } else { Text("Off") }
                    }
                    if model.gameModeEnabled { chip("gamecontroller.fill") { EmptyView() }.help("Game Mode for games") }
                    if let name = gamepad.controllerName { chip(Self.symbol(for: name)) { EmptyView() }.help(Text(verbatim: name)) }
                    if settings.metalHUD { chip("chart.xyaxis.line") { EmptyView() }.help("Performance overlay") }
                }
                .contentShape(.rect)
            }
            }
            .buttonStyle(.mgPlain)
            .accessibilityLabel(Text("Game Settings"))
            .sheet(isPresented: $editing) { GameSettingsSheet(game: game) }
        }
    }

    /// Sony and Xbox pads get their logos; anything else the generic controller.
    nonisolated static func symbol(for name: String) -> String {
        let lower = name.lowercased()
        // Xbox pads are also "Wireless Controller", so they are told apart first.
        if lower.contains("xbox") { return "logo.xbox" }
        if ["dualsense", "dualshock", "wireless controller"].contains(where: lower.contains) { return "logo.playstation" }
        return "gamecontroller"
    }

    /// One glass capsule per fact: its symbol and value in white.
    private func chip<V: View>(_ symbol: String, @ViewBuilder _ value: () -> V) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.white.opacity(0.75))
                .accessibilityHidden(true)
            value()
                .foregroundStyle(.white)
                .monospacedDigit()
        }
        .font(.callout.weight(.semibold))
        .padding(.horizontal, 12)
        .frame(height: 30)
        .glassEffect(.regular, in: .capsule)
    }
}
