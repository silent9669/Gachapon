// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import SwiftUI

/// The intro's whole state at time t, so the view is a pure render of one number. A capsule drops,
/// bounces and rattles, pops open to throw its star out, then catches it and closes into the icon.
enum IntroTimeline {
    static let duration = 2.6
    private static let land = 0.42, rattle = 0.98, pop = 1.28, close = 2.0, snap = 2.2

    struct Frame: Equatable {
        /// 0 shows the window background, 1 the full navy gradient.
        var backdrop = 0.0
        /// Height above the resting place: 1 is just off the top of the window.
        var height = 1.0
        /// Vertical stretch; the width takes the inverse, so the capsule keeps its volume.
        var stretch = 1.0
        /// Capsule rotation in degrees.
        var rotation = 0.0
        /// 0 closed, 1 halves at full separation (overshoots a little as it pops).
        var split = 0.0
        var starScale = 0.0
        /// 0 in its place on the cream half, 1 at the top of its flight.
        var starLift = 0.0
        var starSpin = 0.0
        /// Light behind the capsule as it opens.
        var glow = 0.0
        /// 0 outside the burst window, else 0..1 progress.
        var burst = 0.0
        /// Wordmark progress; each letter starts a little after the one before.
        var word = 0.0
    }

    static func frame(at t: Double) -> Frame {
        let t = min(max(t, 0), duration)
        var f = Frame()
        f.backdrop = easeOut(progress(t, 0, 0.3))
        // Gravity: falling speeds up, and each bounce is a parabola lower and shorter than the last.
        if t < land {
            let fall = progress(t, 0.05, land)
            f.height = 1 - fall * fall
        } else {
            f.height = 0.13 * hop(t, land, 0.78) + 0.03 * hop(t, 0.78, rattle)
        }
        f.stretch += 0.16 * progress(t, 0.05, land) * (1 - progress(t, land, land + 0.09))
        f.stretch -= 0.24 * recoil(t, land) + 0.1 * recoil(t, 0.78) + 0.1 * recoil(t, snap)
        // Rolls in upright, then shakes harder and harder until it pops.
        f.rotation = -220 * (1 - easeOut(progress(t, 0.05, 0.78)))
        if t > rattle, t < pop {
            let shake = progress(t, rattle, pop)
            f.rotation += 9 * shake * sin(shake * 5 * 2 * .pi)
        }
        f.stretch -= 0.08 * progress(t, rattle, pop) * (1 - progress(t, pop, pop + 0.1))
        f.split = overshoot(progress(t, pop, pop + 0.4)) * (1 - easeIn(progress(t, close, snap)))
        let flight = progress(t, pop, snap)
        f.starLift = flight >= 1 ? 0 : sin(.pi * pow(flight, 0.7))
        f.starScale = overshoot(progress(t, pop, pop + 0.3))
        f.starSpin = 360 * easeInOut(flight)
        f.glow = easeOut(progress(t, pop, pop + 0.12)) * (1 - easeInOut(progress(t, pop + 0.12, snap)))
        let burst = progress(t, pop, pop + 0.95)
        f.burst = burst < 1 ? burst : 0
        f.word = progress(t, 1.65, 2.45)
        return f
    }

    /// One letter's own 0..1 within the wordmark's progress; rises past its line and settles.
    static func letter(_ index: Int, of count: Int, word: Double) -> Double {
        let start = 0.5 * Double(index) / Double(max(count - 1, 1))
        return overshoot(progress(word, start, start + 0.5))
    }

    private static func progress(_ t: Double, _ a: Double, _ b: Double) -> Double {
        min(max((t - a) / (b - a), 0), 1)
    }

    /// A parabola from 0 up to 1 and back between a and b.
    private static func hop(_ t: Double, _ a: Double, _ b: Double) -> Double {
        let x = progress(t, a, b)
        return 4 * x * (1 - x)
    }

    /// A squash at an impact that rings out in 0.3 s.
    private static func recoil(_ t: Double, _ impact: Double) -> Double {
        let x = progress(t, impact, impact + 0.3)
        return x > 0 && x < 1 ? sin(x * 2 * .pi) * (1 - x) : 0
    }

    private static func easeIn(_ x: Double) -> Double { x * x * x }
    private static func easeOut(_ x: Double) -> Double { 1 - pow(1 - x, 3) }

    /// Eases out past 1 by about a tenth, then settles.
    private static func overshoot(_ x: Double) -> Double {
        x <= 0 ? 0 : x >= 1 ? 1 : 1 + 2.7 * pow(x - 1, 3) + 1.7 * pow(x - 1, 2)
    }

    private static func easeInOut(_ x: Double) -> Double {
        x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
    }
}

/// Sampled from assets/icon.png; brand colors ignore theme and dark mode.
private enum IntroPalette {
    static let navyTop = Color(red: 62 / 255, green: 62 / 255, blue: 130 / 255)
    static let navyBottom = Color(red: 38 / 255, green: 38 / 255, blue: 86 / 255)
    static let cream = Color(red: 249 / 255, green: 246 / 255, blue: 241 / 255)
    static let coral = Color(red: 255 / 255, green: 131 / 255, blue: 115 / 255)
}

/// A ~2.6 s motion-graphic intro built from the app icon mark, played once per
/// process while startup runs underneath, then cross-faded to the launcher.
struct LaunchIntro: View {
    @Environment(AppModel.self) private var model
    @State private var start: Date?
    @State private var keyMonitor: Any?

    /// `-GachaponDebugIntro <seconds>` renders the intro frozen at that time:
    /// no timer, never finishes, for deterministic captures.
    private static var frozenTime: Double? {
        #if DEBUG
        guard UserDefaults.standard.object(forKey: "GachaponDebugIntro") != nil else { return nil }
        return UserDefaults.standard.double(forKey: "GachaponDebugIntro")
        #else
        return nil
        #endif
    }

    /// Reduce Motion and debug capture runs skip the intro; an explicit
    /// `-GachaponDebugIntro` is the one debug argument that opts back in.
    nonisolated static func shouldPlay(arguments: [String], userReduceMotion: Bool, systemReduceMotion: Bool) -> Bool {
        if userReduceMotion || systemReduceMotion { return false }
        return !arguments.contains { $0.hasPrefix("-GachaponDebug") && !$0.hasPrefix("-GachaponDebugIntro") }
    }

    var body: some View {
        if let frozen = Self.frozenTime {
            content(frame: IntroTimeline.frame(at: frozen), waiting: false)
                #if DEBUG
                .task { await applyDebugCaptureArguments() }
                #endif
        } else {
            TimelineView(.animation) { context in
                let t = start.map { context.date.timeIntervalSince($0) } ?? 0
                let finished = t >= IntroTimeline.duration
                let revealed = model.launcherRevealed
                content(frame: IntroTimeline.frame(at: t), waiting: finished && !revealed)
                    .onChange(of: finished && revealed, initial: true) {
                        if finished && revealed { finish(duration: 0.4) }
                    }
            }
            .contentShape(Rectangle())
            .onTapGesture { finish(duration: 0.2) }
            .onAppear {
                start = Date()
                keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    finish(duration: 0.2)
                    // Any key skips, but Command shortcuts still reach the app.
                    return event.modifierFlags.contains(.command) ? event : nil
                }
            }
            .onDisappear {
                if let keyMonitor { NSEvent.removeMonitor(keyMonitor); self.keyMonitor = nil }
            }
        }
    }

    private func finish(duration: Double) {
        withAnimation(.easeOut(duration: duration)) { model.finishLaunchIntro() }
    }

    private func content(frame: Frame, waiting: Bool) -> some View {
        GeometryReader { geo in
            let d = min(max(0.27 * min(geo.size.width, geo.size.height), 140), 280)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            ZStack {
                Rectangle().fill(.background)
                LinearGradient(colors: [IntroPalette.navyTop, IntroPalette.navyBottom],
                    startPoint: .top, endPoint: .bottom)
                    .opacity(frame.backdrop)
                Canvas { context, _ in
                    draw(context: &context, center: center, diameter: d, drop: center.y + d, frame: frame)
                }
                .accessibilityHidden(true)
                VStack(spacing: 12) {
                    wordmark(progress: frame.word, size: 0.2 * d)
                    ProgressView()
                        .controlSize(.small)
                        .tint(IntroPalette.cream)
                        .opacity(waiting ? 1 : 0)
                }
                .position(x: center.x, y: center.y + d * 1.0)
            }
        }
        .ignoresSafeArea()
        // Full-bleed under the traffic lights, like the launcher pages.
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: Brand.appName))
    }

    private typealias Frame = IntroTimeline.Frame

    private func wordmark(progress: Double, size: Double) -> some View {
        let letters = Array(Brand.appName)
        return HStack(spacing: 1.5) {
            ForEach(letters.indices, id: \.self) { index in
                let shown = IntroTimeline.letter(index, of: letters.count, word: progress)
                Text(verbatim: String(letters[index]))
                    .opacity(min(shown, 1))
                    .offset(y: 0.7 * size * (1 - shown))
            }
        }
        .font(.system(size: size, weight: .heavy, design: .rounded))
        .foregroundStyle(IntroPalette.cream)
    }

    /// Everything but the wordmark, in a coordinate system centred on the mark.
    /// The split runs at -28.5 degrees, measured from the app icon: its unit
    /// vector s rises to the right, its normal n points at the coral side.
    private func draw(context: inout GraphicsContext, center: CGPoint, diameter d: Double, drop: Double, frame: Frame) {
        let s = CGVector(dx: 0.878, dy: -0.477)
        let n = CGVector(dx: 0.477, dy: 0.878)
        let r = d / 2
        let halfGap = 0.035 * d / 2
        let separation = 0.24 * d * frame.split
        let lift = frame.height * drop

        // The shadow on the floor tightens as the capsule comes down.
        let near = max(0, 1 - lift / (1.2 * d))
        var shadow = context
        shadow.opacity = 0.28 * near * frame.backdrop
        shadow.addFilter(.blur(radius: 0.05 * d))
        let width = d * (0.45 + 0.35 * near)
        shadow.fill(Path(ellipseIn: CGRect(x: center.x - width / 2, y: center.y + 0.56 * d, width: width, height: 0.09 * d)), with: .color(.black))

        if frame.glow > 0 {
            let reach = 2.1 * d
            var glow = context
            glow.opacity = frame.glow
            glow.fill(Path(ellipseIn: CGRect(x: center.x - reach, y: center.y - reach, width: 2 * reach, height: 2 * reach)),
                with: .radialGradient(Gradient(colors: [IntroPalette.cream.opacity(0.75), IntroPalette.coral.opacity(0.28), .clear]),
                    center: center, startRadius: 0, endRadius: reach))
        }
        if frame.burst > 0 { drawBurst(context: context, center: center, diameter: d, progress: frame.burst) }

        var capsule = context
        // Squash against the floor, not around the middle.
        capsule.translateBy(x: center.x, y: center.y - lift + r)
        capsule.scaleBy(x: 1 / frame.stretch, y: frame.stretch)
        capsule.translateBy(x: 0, y: -r)
        var star = capsule
        capsule.rotate(by: .degrees(frame.rotation))
        // Each half keeps its closed-icon shape (boundary at +-halfGap) and is
        // translated by +-separation along n: cream up-left, coral down-right.
        var cream = capsule
        cream.translateBy(x: -separation * n.dx, y: -separation * n.dy)
        cream.fill(halfDisc(side: -1, boundary: -halfGap, s: s, n: n, r: r), with: .color(IntroPalette.cream))
        var coral = capsule
        coral.translateBy(x: separation * n.dx, y: separation * n.dy)
        coral.fill(halfDisc(side: 1, boundary: halfGap, s: s, n: n, r: r), with: .color(IntroPalette.coral))

        // At rest the star sits s*0.083d - n*0.187d from the centre, as in the icon. In flight it
        // clears the halves, where cream shows on navy, and turns navy again on the cream half.
        guard frame.starScale > 0 else { return }
        let home = CGPoint(x: s.dx * 0.083 * d - n.dx * (0.187 * d + separation), y: s.dy * 0.083 * d - n.dy * (0.187 * d + separation))
        star.translateBy(x: home.x * (1 - frame.starLift), y: home.y - frame.starLift * 0.95 * d)
        star.rotate(by: .degrees(frame.starSpin))
        let size = frame.starScale * (1 + 0.5 * frame.starLift)
        star.scaleBy(x: size, y: size)
        let shape = sparkle(radius: 0.19 * d)
        star.fill(shape, with: .color(IntroPalette.navyTop))
        star.opacity = min(1, max(0, (frame.starLift - 0.25) / 0.3))
        star.fill(shape, with: .color(IntroPalette.cream))
    }

    /// A shock ring, then confetti that flies out, tumbles and falls. Fixed spread, so frames repeat exactly.
    private func drawBurst(context: GraphicsContext, center: CGPoint, diameter d: Double, progress x: Double) {
        let out = 1 - pow(1 - x, 3)
        var ring = context
        ring.opacity = 0.6 * pow(1 - x, 2)
        let radius = (0.5 + 1.5 * out) * d
        ring.stroke(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius)),
            with: .color(IntroPalette.cream), lineWidth: 0.05 * d * (1 - x))
        for i in 0 ..< 26 {
            // The golden angle spreads the pieces without a visible pattern.
            let angle = Double(i) * 2.39996, reach = (0.95 + 0.85 * Double((i * 7) % 10) / 10) * d
            var piece = context
            piece.opacity = min(1, 2.5 * (1 - x))
            piece.translateBy(x: center.x + cos(angle) * reach * out, y: center.y + sin(angle) * reach * out + 0.55 * d * x * x)
            piece.rotate(by: .radians(angle + x * (i.isMultiple(of: 2) ? 7 : -7)))
            let size = (0.06 + 0.025 * Double(i / 3 % 3)) * d
            let color = i.isMultiple(of: 2) ? IntroPalette.coral : IntroPalette.cream
            switch i % 3 {
            case 0: piece.fill(sparkle(radius: size), with: .color(color))
            case 1: piece.fill(Path(ellipseIn: CGRect(x: -size / 2, y: -size / 2, width: size, height: size)), with: .color(color))
            default: piece.fill(Path(roundedRect: CGRect(x: -size, y: -size / 4, width: 2 * size, height: size / 2), cornerRadius: size / 4), with: .color(color))
            }
        }
    }

    /// The piece of the circle on `side` of the boundary line (offset `boundary`
    /// along n): the arc through the far point closed by the chord.
    private func halfDisc(side: Double, boundary: Double, s: CGVector, n: CGVector, r: Double) -> Path {
        let half = sqrt(max(r * r - boundary * boundary, 0))
        let p1 = CGPoint(x: n.dx * boundary + s.dx * half, y: n.dy * boundary + s.dy * half)
        let p2 = CGPoint(x: n.dx * boundary - s.dx * half, y: n.dy * boundary - s.dy * half)
        let far = CGPoint(x: n.dx * r * side, y: n.dy * r * side)
        let a1 = atan2(p1.y, p1.x), a2 = atan2(p2.y, p2.x), af = atan2(far.y, far.x)
        let sweep = (a2 - a1).truncatingRemainder(dividingBy: 2 * .pi)
        let span = sweep < 0 ? sweep + 2 * .pi : sweep
        var off = (af - a1).truncatingRemainder(dividingBy: 2 * .pi)
        if off < 0 { off += 2 * .pi }
        var path = Path()
        path.move(to: p1)
        path.addArc(center: .zero, radius: r, startAngle: .radians(a1), endAngle: .radians(a2),
            clockwise: off >= span)
        path.closeSubpath()
        return path
    }

    /// The icon's four-point sparkle: tips on the axes, edges bowed inward.
    private func sparkle(radius: Double) -> Path {
        let tips = [CGPoint(x: 0, y: -radius), CGPoint(x: radius, y: 0),
            CGPoint(x: 0, y: radius), CGPoint(x: -radius, y: 0)]
        var path = Path()
        path.move(to: tips[0])
        for i in 0 ..< 4 {
            let quadrant = Double(i) * .pi / 2 + .pi / 4
            path.addQuadCurve(to: tips[(i + 1) % 4],
                control: CGPoint(x: -0.15 * radius * cos(quadrant), y: -0.15 * radius * sin(quadrant)))
        }
        return path
    }

    #if DEBUG
    /// Frozen captures still honour the window size and snapshot hooks that
    /// otherwise run when RootView first appears.
    private func applyDebugCaptureArguments() async {
        let defaults = UserDefaults.standard
        if let spec = defaults.string(forKey: "GachaponDebugWindowSize"), let size = RootView.windowSize(spec) {
            for _ in 0 ..< 20 where !RootView.resizeMainWindow(to: size) {
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
        if let path = defaults.string(forKey: "GachaponDebugSnapshot") { RootView.snapshotWindows(to: path) }
    }
    #endif
}
