// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Launch
import LauncherCore
import SwiftUI

/// Everything about how games run, on one page: graphics shared by every game on the left;
/// Game Mode, the controller and the While Playing actions on the right.
struct PlaySettingsView: View {
    @Environment(AppModel.self) private var model

    private var reference: LauncherGame? {
        model.visibleGames.first { model.gameRecord($0.id) != nil } ?? model.visibleGames.first
    }

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            if let reference {
                GameSettingsSections(game: reference, applyToAll: true)
                    .frame(maxWidth: .infinity, alignment: .top)
            }
            Form {
                Section {
                    Toggle("Game Mode for games", isOn: Binding(get: { model.gameModeEnabled }, set: { model.gameModeEnabled = $0 }))
                    Picker(selection: Binding(get: { model.controllerMode }, set: { model.controllerMode = $0 })) {
                        Text(verbatim: ControllerMode.playStation.optionTitle).tag(ControllerMode.playStation)
                        Text(verbatim: ControllerMode.xbox.optionTitle).tag(ControllerMode.xbox)
                    } label: {
                        Text("Controller")
                    }
                }
                WhilePlayingSection(boost: model.playBoost)
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .frame(maxWidth: 440)
        }
        .padding(20)
        .frame(maxWidth: 1100, maxHeight: .infinity, alignment: .top)
        .frame(maxWidth: .infinity)
        .pageBackground()
        .themedSurface()
        .navigationTitle("Play Settings")
    }
}
