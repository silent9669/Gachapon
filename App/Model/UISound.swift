// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit

/// Short interface sounds: the ones macOS itself uses, played from the system and never copied into
/// the app. The owner picked them by ear. A sound macOS drops stays silent.
@MainActor enum UISound: CaseIterable {
    case move, press, primary, back, page, open, close, on, off, select, copy, refresh, delete, success, failure, launch, finish

    static let defaultsKey = "interfaceSounds"
    /// Unit tests press the same buttons.
    private static let silent = NSClassFromString("XCTestCase") != nil
    private static var loaded: [UISound: NSSound] = [:]
    private static var last: (player: NSSound, sound: UISound, at: ContinuousClock.Instant)?

    private var source: (file: String, volume: Float) {
        let alerts = "/System/Library/Sounds/", sounds = "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/"
        let system = "\(sounds)system/"
        return switch self {
        case .move: ("\(system)Media Keys.aif", 0.12)
        case .press, .select: ("\(alerts)Tink.aiff", 0.3)
        case .primary: ("\(alerts)Pop.aiff", 0.4)
        case .back: ("\(alerts)Bottle.aiff", 0.35)
        case .page: ("\(system)Media Keys.aif", 0.3)
        case .open: ("\(system)Volume Mount.aif", 0.45)
        case .close: ("\(system)head_gestures_partial_shake.caf", 0.45)
        case .on: ("\(system)mic_unmute.caf", 0.45)
        case .off: ("\(system)mic_mute.caf", 0.45)
        case .copy: ("\(system)head_gestures_partial_nod.caf", 0.5)
        case .refresh: ("\(system)media_handoff.caf", 0.3)
        case .delete: ("\(sounds)dock/poof item off dock.aif", 0.7)
        case .success: ("\(system)payment_success.aif", 0.5)
        case .failure: ("\(system)payment_failure.aif", 0.4)
        case .launch: ("\(alerts)Hero.aiff", 0.45)
        case .finish: ("\(system)acknowledgment_sent.caf", 0.6)
        }
    }

    var sound: NSSound? { NSSound(contentsOfFile: source.file, byReference: true) }

    static func play(_ sound: UISound) {
        guard !silent, UserDefaults.standard.object(forKey: defaultsKey) as? Bool ?? true, let player = loaded[sound] ?? sound.sound else { return }
        loaded[sound] = player
        // A control with its own sound takes over from the press that reached it.
        if let last, last.sound == .press, last.at.duration(to: .now) < .milliseconds(60) { last.player.stop() }
        player.volume = sound.source.volume
        // A quick second press starts the sound over.
        player.stop()
        player.play()
        last = (player, sound, .now)
    }
}
