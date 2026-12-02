import SwiftUI

/// Little effects drawn around the capybara (SwiftUI shapes only, no text).
enum CapyFX: Equatable {
    case none, fireflies, stars, lantern, zzz
}

/// The animated capybara: joint rig (breathing, head, hat, arms), periodic blink (poses with a
/// blink frame), crossfade when the pose changes, and a hop + wave/yawn when tapped.
/// Reduce Motion: a still pose, no particles (a tap still swaps the pose, without the hop).
struct CapyView: View {
    var pose: CapyPose
    var height: CGFloat
    var fx: CapyFX = .none
    var interactive = true
    /// Bumping this from outside plays the tap reaction (pull-to-refresh, demo).
    var poke: Int = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reaction: CapyPose?
    @State private var hop: CGFloat = 0
    @State private var taps = 0
    /// The pose being faded out and when the swap started (crossfade drawn in the canvas).
    @State private var previous: CapyPose?
    @State private var swappedAt = Date.distantPast

    private var shown: CapyPose { reaction ?? pose }

    var body: some View {
        Group {
            if reduceMotion {
                still
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { ctx in
                    animated(t: ctx.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .frame(height: height)
        .contentShape(Rectangle())
        .onTapGesture { if interactive { react() } }
        .onChange(of: poke) { _, _ in react() }
        .onChange(of: shown) { old, _ in previous = old; swappedAt = Date() }
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .accessibilityHidden(true)
    }

    private var still: some View {
        Image(shown.imageName)
            .resizable()
            .scaledToFit()
            .frame(height: height)
    }

    /// Joint animation (the same mesh-warp rig as the watch, Rig/CapyRig.swift): head, hat,
    /// arms and tail move on their own, a beat behind the body, so it reads as alive even small.
    /// The still picture keeps the layout; the rig draws over it in a slightly larger canvas so
    /// a hop or a waving arm is never clipped.
    private func animated(t: Double) -> some View {
        let p = shown
        let canvasH = height * 1.3
        let canvasW = height * 1.7
        return ZStack {
            if fx != .none {
                CapyParticles(fx: fx, pose: p, t: t)
                    .frame(width: height * 1.35, height: height * 1.2)
            }
            still.opacity(0)
                .overlay(alignment: .bottom) {
                    Canvas { ctx, size in
                        // New pose fades in fast, the old one leaves a beat later, so the body
                        // never thins out mid-swap; a small squash sells the change.
                        let dt = Date().timeIntervalSince(swappedAt)
                        let inA = Ease.smooth(dt / 0.25)
                        if let prev = previous, dt < 0.5 {
                            for var f in Self.rigFrames(prev, t: t) {
                                f.alpha *= 1 - Ease.smooth((dt - 0.15) / 0.3)
                                Rig.draw(f, in: ctx, size: size, height: height)
                            }
                        }
                        for var f in Self.rigFrames(p, t: t) {
                            f.alpha *= inA
                            let squash = 0.05 * Ease.wiggle(dt, k: 4, w: 9)
                            f.sy -= squash
                            f.sx += squash * 0.6
                            Rig.draw(f, in: ctx, size: size, height: height)
                        }
                    }
                    .frame(width: canvasW, height: canvasH)
                    // Rig.draw stands the feet 3% above the canvas bottom; line them up with the picture.
                    .offset(y: canvasH * 0.03)
                    .allowsHitTesting(false)
                }
                .offset(y: hop)
        }
    }

    /// The resting loop of a pose, with a soft blink when the pose has an eyes-closed twin.
    static func rigFrames(_ pose: CapyPose, t: Double) -> [RigFrame] {
        let f = PoseMotion.idle(pose, t: t)
        guard let blink = pose.blinkImageName, isBlinking(t) else { return [f] }
        var closed = f
        closed.image = blink
        return [f, closed]
    }

    /// A blink of about 120 ms every 3–6 s (jittered per cycle, deterministic).
    static func isBlinking(_ t: Double) -> Bool {
        let cycle = 4.5
        let k = floor(t / cycle)
        var h = UInt64(bitPattern: Int64(k)) &* 0x9E37_79B9_7F4A_7C15
        h ^= h >> 31
        let offset = Double(h % 1000) / 1000 * 3.0      // 0…3 s into the cycle → gaps of 1.5–7.5 s, mean 4.5 s
        let local = t - k * cycle
        return local >= offset && local < offset + 0.12
    }

    private func react() {
        taps += 1
        let next: CapyPose = (taps % 2 == 1) ? .wave : .yawn
        withAnimation(.easeInOut(duration: 0.25)) { reaction = next }
        if !reduceMotion {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.5)) { hop = -height * 0.16 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) { hop = 0 }
            }
        }
        let mine = taps
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            guard mine == taps else { return }
            withAnimation(.easeInOut(duration: 0.5)) { reaction = nil }
        }
    }
}

/// Fireflies, floating stars, a lantern glow or rising "Zz" — all drawn as shapes.
struct CapyParticles: View {
    var fx: CapyFX
    var pose: CapyPose
    var t: Double

    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            switch fx {
            case .none:
                break
            case .fireflies:
                g.addFilter(.shadow(color: Color(hex: 0xFFE07A, opacity: 0.9), radius: 5))
                for i in 0..<8 {
                    let fi = Double(i)
                    let x = w * (0.5 + 0.42 * sin(t * (0.35 + fi * 0.05) + fi * 1.7))
                    let y = h * (0.45 + 0.38 * sin(t * (0.5 + fi * 0.04) + fi * 2.3))
                    let a = 0.35 + 0.65 * max(0, sin(t * 2.2 + fi * 1.3))
                    let r = 2.2 + (i % 3 == 0 ? 1.0 : 0)
                    g.opacity = a
                    g.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFFF1A8)))
                }
            case .stars:
                g.addFilter(.shadow(color: Color(hex: 0xFFDC8C, opacity: 0.7), radius: 3))
                for i in 0..<6 {
                    let fi = Double(i)
                    let period = 4.0 + fi * 0.6
                    let phase = ((t + fi * 1.3).truncatingRemainder(dividingBy: period)) / period   // 0…1 rise
                    let x = w * (0.12 + 0.76 * ((fi * 0.37).truncatingRemainder(dividingBy: 1)))
                    let y = h * (0.85 - 0.75 * phase)
                    g.opacity = sin(phase * .pi)
                    let s = 3.5 + Double(i % 3)
                    g.fill(Self.star(center: CGPoint(x: x, y: y), r: s), with: .color(Color(hex: 0xFFE9A8)))
                }
            case .lantern:
                // The lantern hangs at the lower left of the lantern pose.
                let c = CGPoint(x: w * 0.5 - h * 0.225, y: h * 0.65)
                let pulse = 0.75 + 0.25 * sin(t * 2.4)
                let r = h * 0.30 * (0.9 + 0.1 * pulse)
                g.opacity = 0.55 * pulse
                g.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                       with: .radialGradient(Gradient(colors: [Color(hex: 0xFFD98A, opacity: 0.9), Color(hex: 0xFFD98A, opacity: 0)]),
                                             center: c, startRadius: 0, endRadius: r))
            case .zzz:
                for i in 0..<3 {
                    let fi = Double(i)
                    let period = 3.6
                    let phase = ((t + fi * 1.2).truncatingRemainder(dividingBy: period)) / period
                    let x = w * (0.62 + 0.18 * phase) + 4 * sin(t * 1.5 + fi)
                    let y = h * (0.30 - 0.26 * phase)
                    let s = h * (0.05 + 0.04 * phase)
                    g.opacity = sin(phase * .pi) * 0.9
                    var z = Path()
                    z.move(to: CGPoint(x: x - s / 2, y: y - s / 2))
                    z.addLine(to: CGPoint(x: x + s / 2, y: y - s / 2))
                    z.addLine(to: CGPoint(x: x - s / 2, y: y + s / 2))
                    z.addLine(to: CGPoint(x: x + s / 2, y: y + s / 2))
                    g.stroke(z, with: .color(Theme.goldPale), style: StrokeStyle(lineWidth: max(1.5, s * 0.16), lineCap: .round, lineJoin: .round))
                }
            }
        }
        .allowsHitTesting(false)
    }

    static func star(center c: CGPoint, r: Double) -> Path {
        var p = Path()
        for i in 0..<8 {
            let ang = Double(i) * .pi / 4 - .pi / 2
            let rr = i % 2 == 0 ? r : r * 0.38
            let pt = CGPoint(x: c.x + rr * cos(ang), y: c.y + rr * sin(ang))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

/// A moon whose lit area shows how full a night was (0…1): a dark disc with a soft rim,
/// and the lit part bounded by a proper terminator (half-ellipse), waxing from the right.
struct MoonPhase: View {
    var fraction: Double
    var size: CGFloat = 40

    var body: some View {
        let k = min(1, max(0, fraction))
        Canvas { g, sz in
            let r = min(sz.width, sz.height) / 2
            let c = CGPoint(x: sz.width / 2, y: sz.height / 2)
            let disc = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            // Shadowed moon (earthshine) with a faint rim, so a thin crescent still reads as a moon.
            g.fill(disc, with: .color(Color(hex: 0x2B3A6A)))
            g.stroke(disc, with: .color(Color(hex: 0xFBE5A6, opacity: 0.28)), lineWidth: 1)
            guard k > 0.001 else { return }
            var lit = Path()
            if k >= 0.999 {
                lit = disc
            } else {
                // Right half-circle from top to bottom…
                lit.move(to: CGPoint(x: c.x, y: c.y - r))
                lit.addArc(center: c, radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
                // …then back up along the terminator: an ellipse with x-radius |2k − 1| · r.
                let rx = abs(2 * k - 1) * r
                let steps = 24
                for i in 0...steps {
                    let a = Double.pi / 2 - Double(i) / Double(steps) * Double.pi   // +90° → −90°
                    let x = k >= 0.5 ? c.x - rx * cos(a) : c.x + rx * cos(a)
                    lit.addLine(to: CGPoint(x: x, y: c.y + r * sin(a)))
                }
                lit.closeSubpath()
            }
            g.drawLayer { l in
                l.addFilter(.shadow(color: Color(hex: 0xFBE5A6, opacity: 0.55 * k), radius: 4))
                l.fill(lit, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFF1C4), Color(hex: 0xF5D27A)]),
                                                   startPoint: CGPoint(x: c.x - r, y: c.y - r), endPoint: CGPoint(x: c.x + r, y: c.y + r)))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: Dynamic Type

extension DynamicTypeSize {
    /// Roughly Apple's body-text scaling, relative to Large.
    var fontScale: CGFloat {
        switch self {
        case .xSmall: return 0.82
        case .small: return 0.88
        case .medium: return 0.94
        case .large: return 1
        case .xLarge: return 1.12
        case .xxLarge: return 1.23
        case .xxxLarge: return 1.35
        case .accessibility1: return 1.6
        case .accessibility2: return 1.9
        case .accessibility3: return 2.2
        case .accessibility4: return 2.5
        case .accessibility5: return 2.8
        @unknown default: return 1
        }
    }
}

/// A fixed design size that follows Dynamic Type (capped, so decorative layouts survive).
struct ScaledFont: ViewModifier {
    var size: CGFloat
    var weight: Font.Weight = .regular
    var design: Font.Design = .default
    var maxScale: CGFloat = 1.6
    @Environment(\.dynamicTypeSize) private var dts

    func body(content: Content) -> some View {
        content.font(.system(size: size * min(maxScale, dts.fontScale), weight: weight, design: design))
    }
}

extension View {
    func scaledFont(_ size: CGFloat, _ weight: Font.Weight = .regular, design: Font.Design = .default, max: CGFloat = 1.6) -> some View {
        modifier(ScaledFont(size: size, weight: weight, design: design, maxScale: max))
    }
}
