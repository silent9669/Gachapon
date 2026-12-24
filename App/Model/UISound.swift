// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit

/// Short interface sounds, synthesized so no audio files ship with the app. They share one scale
/// (D major pentatonic) and a small room, so any two that overlap fit together.
@MainActor enum UISound: CaseIterable {
    case move, press, primary, back, page, open, close, on, off, select, copy, refresh, delete, success, failure, launch, finish

    static let defaultsKey = "interfaceSounds"
    /// Unit tests press the same buttons.
    private static let silent = NSClassFromString("XCTestCase") != nil
    private static var loaded: [UISound: [NSSound]] = [:]
    private static var turn = 0
    private static var last: (player: NSSound, sound: UISound, at: ContinuousClock.Instant)?

    /// One struck tone. `bend` is the pitch it starts at, as a factor, before settling.
    private struct Tone {
        enum Body { case glass, wood, air }
        let body: Body, pitch: Double
        var at = 0.0, decay = 0.05, level = 1.0, bend = 1.0, pan = 0.0
        /// Partials as pitch factor, level and how much faster they fade than the tone.
        var partials: [(factor: Double, level: Double, fade: Double)] {
            switch body {
            case .glass: [(1, 1, 1), (2.76, 0.28, 2.2), (5.4, 0.1, 4)]
            case .wood: [(1, 1, 1), (3.93, 0.22, 5), (9.2, 0.05, 9)]
            case .air: []
            }
        }
    }

    private var tones: [Tone] {
        switch self {
        case .move: [Tone(body: .wood, pitch: 1175, decay: 0.014, level: 0.5)]
        case .press: [Tone(body: .wood, pitch: 587, decay: 0.028, level: 0.9, bend: 1.35)]
        case .primary: [Tone(body: .wood, pitch: 440, decay: 0.05, bend: 1.3), Tone(body: .glass, pitch: 1175, at: 0.03, decay: 0.09, level: 0.5, pan: 0.2)]
        case .back: [Tone(body: .wood, pitch: 740, decay: 0.03, level: 0.8), Tone(body: .wood, pitch: 494, at: 0.055, decay: 0.045, pan: -0.3)]
        case .page: [Tone(body: .air, pitch: 2400, decay: 0.035, level: 0.35, pan: -0.3), Tone(body: .glass, pitch: 880, at: 0.015, decay: 0.05, level: 0.6, pan: 0.2)]
        case .open: [Tone(body: .air, pitch: 1600, decay: 0.06, level: 0.4), Tone(body: .glass, pitch: 587, at: 0.01, decay: 0.07, level: 0.6, pan: -0.2),
            Tone(body: .glass, pitch: 880, at: 0.06, decay: 0.09, level: 0.6, pan: 0.2)]
        case .close: [Tone(body: .glass, pitch: 880, decay: 0.05, level: 0.5, pan: 0.2), Tone(body: .glass, pitch: 587, at: 0.05, decay: 0.07, level: 0.6, pan: -0.2)]
        case .on: [Tone(body: .wood, pitch: 659, decay: 0.022, level: 0.8), Tone(body: .glass, pitch: 1319, at: 0.045, decay: 0.07, level: 0.6, pan: 0.15)]
        case .off: [Tone(body: .wood, pitch: 659, decay: 0.022, level: 0.8), Tone(body: .wood, pitch: 440, at: 0.045, decay: 0.05, level: 0.8, pan: -0.15)]
        case .select: [Tone(body: .wood, pitch: 988, decay: 0.02, level: 0.6), Tone(body: .wood, pitch: 1319, at: 0.03, decay: 0.03, level: 0.6)]
        case .copy: [Tone(body: .wood, pitch: 1480, decay: 0.012, level: 0.6, pan: -0.3), Tone(body: .wood, pitch: 1760, at: 0.065, decay: 0.018, level: 0.7, pan: 0.3)]
        case .refresh: [Tone(body: .glass, pitch: 587, decay: 0.035, level: 0.5, pan: -0.4), Tone(body: .glass, pitch: 740, at: 0.05, decay: 0.035, level: 0.5),
            Tone(body: .glass, pitch: 988, at: 0.1, decay: 0.06, level: 0.5, pan: 0.4)]
        case .delete: [Tone(body: .air, pitch: 700, decay: 0.05, level: 0.4), Tone(body: .wood, pitch: 220, decay: 0.08, bend: 1.9)]
        case .success: [Tone(body: .glass, pitch: 587, decay: 0.12, level: 0.5, pan: -0.3), Tone(body: .glass, pitch: 880, at: 0.09, decay: 0.14, level: 0.5),
            Tone(body: .glass, pitch: 1480, at: 0.18, decay: 0.22, level: 0.5, pan: 0.3)]
        case .failure: [Tone(body: .wood, pitch: 294, decay: 0.07, level: 0.9), Tone(body: .wood, pitch: 247, at: 0.13, decay: 0.11, level: 0.9)]
        case .launch: [Tone(body: .air, pitch: 900, decay: 0.22, level: 0.35), Tone(body: .wood, pitch: 147, decay: 0.2, level: 0.9, bend: 1.5),
            Tone(body: .glass, pitch: 587, at: 0.08, decay: 0.22, level: 0.45, pan: -0.5), Tone(body: .glass, pitch: 880, at: 0.17, decay: 0.24, level: 0.45, pan: 0.5),
            Tone(body: .glass, pitch: 1175, at: 0.26, decay: 0.3, level: 0.45)]
        case .finish: [Tone(body: .glass, pitch: 1175, decay: 0.14, level: 0.45, pan: 0.4), Tone(body: .glass, pitch: 880, at: 0.12, decay: 0.16, level: 0.45),
            Tone(body: .glass, pitch: 587, at: 0.24, decay: 0.28, level: 0.55, pan: -0.4)]
        }
    }
    private var volume: Float {
        switch self {
        case .move: 0.14
        case .launch, .success, .finish, .failure: 0.34
        default: 0.24
        }
    }
    /// The sounds heard most come in steps of the scale, so a run of them isn't one repeated beep.
    var variants: [Double] { self == .move ? [1, 1.122, 1.26, 1.122] : self == .press ? [1, 1.06, 0.95] : [1] }

    static func play(_ sound: UISound) {
        guard !silent, UserDefaults.standard.object(forKey: defaultsKey) as? Bool ?? true else { return }
        let players = loaded[sound] ?? sound.variants.compactMap { NSSound(data: sound.wave(pitch: $0)) }
        loaded[sound] = players
        guard !players.isEmpty else { return }
        // A control with its own sound takes over from the press that reached it.
        if let last, last.sound == .press, last.at.duration(to: .now) < .milliseconds(60) { last.player.stop() }
        turn += 1
        let player = players[turn % players.count]
        player.volume = sound.volume
        // A quick second press starts the sound over.
        player.stop()
        player.play()
        last = (player, sound, .now)
    }

    /// A 16-bit stereo WAV: the tones, then short echoes that alternate sides and get darker.
    func wave(pitch: Double = 1, rate: Int = 44_100) -> Data {
        let tones = tones, tail = 0.12
        let count = Int(((tones.map { $0.at + $0.decay * 6 }.max() ?? 0) + tail) * Double(rate))
        var left = [Double](repeating: 0, count: count), right = left
        for tone in tones {
            let first = Int(tone.at * Double(rate))
            var phase = 0.0, noise = UInt32(22_695_477), low = 0.0, band = 0.0
            for index in first..<count {
                let t = Double(index - first) / Double(rate)
                if t > tone.decay * 7 { break }
                var value = 0.0
                if tone.body == .air {
                    // Noise through a band-pass that rises while it swells and fades.
                    noise = noise &* 1_664_525 &+ 1_013_904_223
                    let white = Double(noise) / Double(UInt32.max) * 2 - 1
                    let tuning = 2 * sin(.pi * min(tone.pitch * (1 + t * 4), 6_000) / Double(rate))
                    low += tuning * band
                    band += tuning * (white - low - 0.8 * band)
                    value = band * (t / tone.decay) * exp(1 - t / tone.decay)
                } else {
                    phase += 2 * .pi * tone.pitch * pitch * (1 + (tone.bend - 1) * exp(-t / 0.008)) / Double(rate)
                    for partial in tone.partials { value += partial.level * exp(-t * partial.fade / tone.decay) * sin(phase * partial.factor) }
                    // A millisecond and a half of attack keeps the start from clicking.
                    value *= min(1, t / 0.0015)
                }
                value *= tone.level
                left[index] += value * (1 - max(0, tone.pan)); right[index] += value * (1 + min(0, tone.pan))
            }
        }
        for (delay, gain, crossed) in [(0.019, 0.22, true), (0.037, 0.14, false), (0.061, 0.08, true)] {
            let offset = Int(delay * Double(rate)), dryLeft = left, dryRight = right
            var darkLeft = 0.0, darkRight = 0.0
            for index in offset..<count {
                darkLeft += 0.3 * (dryLeft[index - offset] - darkLeft); darkRight += 0.3 * (dryRight[index - offset] - darkRight)
                left[index] += gain * (crossed ? darkRight : darkLeft); right[index] += gain * (crossed ? darkLeft : darkRight)
            }
        }
        let peak = max(zip(left, right).map { max(abs($0), abs($1)) }.max() ?? 1, 0.001), fade = rate / 100
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = UInt32(count * 4)
        data.append(contentsOf: "RIFF".utf8); append(36 + bytes); data.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16)); append(UInt16(1)); append(UInt16(2)); append(UInt32(rate)); append(UInt32(rate * 4)); append(UInt16(4)); append(UInt16(16))
        data.append(contentsOf: "data".utf8); append(bytes)
        for index in 0..<count {
            let end = min(1, Double(count - 1 - index) / Double(fade)) * 0.8 / peak * Double(Int16.max)
            append(Int16(left[index] * end)); append(Int16(right[index] * end))
        }
        return data
    }
}
