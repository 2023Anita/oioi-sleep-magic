import SwiftUI

/// A number that counts up when its value animates.
struct CountingNumber: View, Animatable {
    var value: Double
    var font: Font
    var color: Color

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text("\(Int(value.rounded()))")
            .font(font)
            .foregroundStyle(color)
            .monospacedDigit()
    }
}

/// "Moonlight charge" ring: fills 0 → score with a soft glow and a bright tip.
struct MoonRing: View {
    var progress: Double          // 0…1 (animated)
    var score: Int?
    var label: String
    var size: CGFloat = 118

    var body: some View {
        let line: CGFloat = size * 0.076
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.12), lineWidth: line)
            Circle()
                .trim(from: 0, to: max(0.0001, progress))
                .stroke(Theme.ringGradient, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .blur(radius: 4)
                .opacity(0.6)
            Circle()
                .trim(from: 0, to: max(0.0001, progress))
                .stroke(Theme.ringGradient, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            // Bright tip at the end of the arc.
            Circle()
                .fill(Color(hex: 0xFFF6D8))
                .frame(width: line * 0.7, height: line * 0.7)
                .offset(y: -(size - line) / 2)
                .rotationEffect(.degrees(360 * progress))
                .opacity(progress > 0.02 ? 1 : 0)
            VStack(spacing: 2) {
                if score != nil {
                    CountingNumber(value: progress * 100, font: Theme.number(size * 0.34), color: Theme.goldLight)
                } else {
                    Text("–").font(Theme.number(size * 0.3)).foregroundStyle(Theme.goldLight)
                }
                Text(label)
                    .font(.system(size: max(10, size * 0.095)))
                    .foregroundStyle(Theme.cream.opacity(0.75))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(label) \(score.map(String.init) ?? "–")"))
    }
}

/// Twinkling star dust. Static when Reduce Motion is on.
struct Sparkles: View {
    var count: Int = 22
    var area: CGSize? = nil
    var intensity: Double = 1
    var seed: UInt64 = 7
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct P { var x, y, size, phase, speed: Double }

    private var particles: [P] {
        var s = seed
        func r() -> Double {
            s = s &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(s >> 11) / Double(1 << 53)
        }
        return (0..<count).map { _ in P(x: r(), y: r(), size: 2 + r() * 3, phase: r() * 6, speed: 0.6 + r() * 1.2) }
    }

    var body: some View {
        let ps = particles
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { ctx in
            let t = reduceMotion ? 1.0 : ctx.date.timeIntervalSinceReferenceDate
            Canvas { g, size in
                g.addFilter(.shadow(color: Color(hex: 0xFFDC8C, opacity: 0.7), radius: 4))
                for p in ps {
                    let a = reduceMotion ? 0.6 : 0.5 + 0.5 * sin((t + p.phase) * p.speed * 3)
                    let drift = reduceMotion ? 0 : -((t * 8 + p.phase * 10).truncatingRemainder(dividingBy: 30))
                    let rect = CGRect(x: p.x * size.width, y: p.y * size.height + drift, width: p.size, height: p.size)
                    g.opacity = a * intensity
                    g.fill(Path(ellipseIn: rect), with: .color(Color(hex: 0xFFE9A8)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The capybara in one of its poses, breathing gently; crossfades when the pose changes.
struct PoseView: View {
    var pose: CapyPose
    var height: CGFloat
    var roll: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let speed = pose == .sleep ? 2.2 : 3.2
            let br = reduceMotion ? 1 : 1 + 0.015 * sin(t * speed)
            ZStack {
                ForEach(CapyPose.allCases, id: \.self) { p in
                    Image(p.imageName)
                        .resizable()
                        .scaledToFit()
                        .frame(height: height)
                        .opacity(p == pose ? 1 : 0)
                }
            }
            .scaleEffect(x: 2 - br, y: br, anchor: .bottom)
            .rotationEffect(.degrees(roll))
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: pose)
        }
        .accessibilityHidden(true)
    }
}

/// A moon whose lit part shows how full a night was (0…1).
struct MoonPhase: View {
    var fraction: Double
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            Circle().fill(Color(hex: 0xFBE5A6))
            Circle()
                .fill(Color(hex: 0x24325E))
                .offset(x: -size * CGFloat(min(1, max(0, fraction))))
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .shadow(color: Color(hex: 0xFBE5A6, opacity: 0.35 * fraction), radius: 6)
        .accessibilityHidden(true)
    }
}

/// "Last night's hills": core / REM / deep sleep drawn as layered hills under a starry sky.
struct HillsView: View {
    var profile: HillProfile
    var rise: [Double]     // per layer 0…1 (back, middle, front)
    var stars: Double      // 0…1

    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            let rect = CGRect(origin: .zero, size: size)
            g.fill(Path(roundedRect: rect, cornerRadius: 14),
                   with: .linearGradient(Gradient(colors: [Theme.skyTop, Theme.skyBottom]),
                                         startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            g.clip(to: Path(roundedRect: rect, cornerRadius: 14))
            // stars
            let starPts: [(Double, Double, Double)] = [(0.09, 0.13, 1.2), (0.29, 0.09, 1), (0.49, 0.16, 1.4), (0.65, 0.1, 1),
                                                       (0.82, 0.15, 1.2), (0.93, 0.08, 1), (0.39, 0.27, 0.8), (0.72, 0.3, 0.9)]
            for (i, s) in starPts.enumerated() {
                let a = min(1, max(0, stars * Double(starPts.count) - Double(i)))
                g.opacity = a
                g.fill(Path(ellipseIn: CGRect(x: s.0 * w, y: s.1 * h, width: s.2 * 2, height: s.2 * 2)),
                       with: .color(Theme.star))
            }
            g.opacity = 1
            let layers: [([Double], Color, Double)] = profile.hasStages
                ? [(profile.core, Theme.core, 0.55), (profile.rem, Theme.rem, 0.75), (profile.deep, Theme.deep, 1.0)]
                : [(profile.core, Theme.core, 0.7)]
            for (i, layer) in layers.enumerated() {
                let r = i < rise.count ? rise[i] : 1
                guard r > 0, layer.0.count > 1 else { continue }
                var path = Self.hill(layer.0, size: size)
                path = path.offsetBy(dx: 0, dy: (1 - r) * h * 0.7)
                g.opacity = r
                g.fill(path, with: .color(layer.1.opacity(layer.2)))
            }
            // awake moments: small gold dots resting on the back hill
            g.opacity = rise.last ?? 1
            for x in profile.awake {
                let idx = min(profile.core.count - 1, max(0, Int(x * Double(profile.core.count - 1))))
                let y = h - profile.core[idx] * h * 0.9
                g.fill(Path(ellipseIn: CGRect(x: x * w - 2.4, y: y - 6, width: 4.8, height: 4.8)), with: .color(Theme.gold))
            }
        }
        .accessibilityHidden(true)
    }

    static func hill(_ values: [Double], size: CGSize) -> Path {
        let w = size.width, h = size.height
        let n = values.count
        let pts = values.enumerated().map { i, v in
            CGPoint(x: w * CGFloat(i) / CGFloat(n - 1), y: h - CGFloat(v) * h * 0.9)
        }
        var p = Path()
        p.move(to: CGPoint(x: 0, y: h))
        p.addLine(to: pts[0])
        for i in 1..<pts.count {
            let mid = CGPoint(x: (pts[i - 1].x + pts[i].x) / 2, y: (pts[i - 1].y + pts[i].y) / 2)
            p.addQuadCurve(to: mid, control: pts[i - 1])
        }
        p.addLine(to: pts[n - 1])
        p.addLine(to: CGPoint(x: w, y: h))
        p.closeSubpath()
        return p
    }
}

/// Small round "oioi" seal used as the Settings button.
struct Seal: View {
    var body: some View {
        Text("oioi")
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .foregroundStyle(Theme.seal)
            .frame(width: 38, height: 38)
            .background(Circle().fill(Theme.cream.opacity(0.85)))
            .overlay(Circle().strokeBorder(Theme.seal, lineWidth: 1.5))
    }
}

/// The three fixed notices from the copy library, shown on every screen.
struct NoticeFooter: View {
    var notices: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(notices, id: \.self) { n in
                HStack(alignment: .top, spacing: 6) {
                    Text("·")
                    Text(n).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(.system(size: 11))
        .foregroundStyle(Theme.cream.opacity(0.55))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 6)
        .padding(.top, 6)
    }
}

struct WhyLink: View {
    var body: some View {
        HStack(spacing: 4) {
            Text(LS("Why am I saying this?"))
            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
        }
        .font(.system(size: 12))
        .foregroundStyle(Theme.link)
    }
}
