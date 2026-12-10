// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Launch

@MainActor extension AppModel {
    func surroundSound(for gameID: String) -> Bool { launchSettings(for: gameID).surroundSound }

    func setSurroundSound(_ enabled: Bool, for gameID: String) throws {
        var settings = launchSettings(for: gameID)
        settings.surroundSound = enabled
        try saveLaunchSettings(settings, for: gameID)
    }

    func offersSurround(for gameID: String) -> Bool {
        let settings = launchSettings(for: gameID)
        return LaunchResolver.offersSurroundSound(gameID, backend: settings.backend,
            runtimeBundleID: runtimeProfile(for: settings.backend))
    }
}
