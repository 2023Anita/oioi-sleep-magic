import SwiftUI

enum WTheme {
    static let night = Color(hex: 0x0B1026)
    static let deep = Color(hex: 0x141C3F)
    static let sky = Color(hex: 0x27326E)
    static let gold = Color(hex: 0xF2C96B)
    static let goldPale = Color(hex: 0xFFE7A6)
    static let goldDeep = Color(hex: 0xE9A93F)
    static let link = Color(hex: 0xBFD0F2)
    static let rem = Color(hex: 0x9A86D9)
    static let track = Color(hex: 0x2C3768)

    /// Full-bleed night sky: indigo at the top fading into midnight, the way the iPhone app's sky does.
    static var sky_gradient: LinearGradient {
        LinearGradient(stops: [.init(color: sky, location: 0), .init(color: deep, location: 0.45), .init(color: night, location: 1)],
                       startPoint: .top, endPoint: .bottom)
    }

    /// Kept for the empty page and the notification.
    static var background: some View { NightSky(moonGlow: true).ignoresSafeArea() }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

/// The sky behind every page: gradient, a soft moon glow in the top corner, a few twinkling
/// stars, and an optional pool of moonlight where the capybara sits. Still in always-on.
struct NightSky: View {
    var moonGlow = true
    /// Centre of the moonlight pool as a fraction of the page (nil = none).
    var pool: UnitPoint? = nil

    @Environment(\.isLuminanceReduced) private var dimmed

    private static let stars: [(Double, Double, Double, Double)] = (0..<22).map { i in
        let f = Double(i)
        let x = (f * 0.6180339).truncatingRemainder(dividingBy: 1)
        let y = (f * 0.3819660 + 0.07 * f * f).truncatingRemainder(dividingBy: 1) * 0.62
        let s = i % 5 == 0 ? 1.6 : (i % 2 == 0 ? 1.1 : 0.8)
        return (x, y, s, f * 1.7)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 10, paused: dimmed)) { tl in
            let t = dimmed ? 0 : tl.date.timeIntervalSinceReferenceDate
            Canvas { g, size in
                g.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                    Gradient(stops: [.init(color: WTheme.sky, location: 0), .init(color: WTheme.deep, location: 0.45),
                                     .init(color: WTheme.night, location: 1)]),
                    startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                if moonGlow {
                    let c = CGPoint(x: size.width * 0.92, y: -size.height * 0.04)
                    let r = size.width * 0.75
                    g.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                           with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE7A6, opacity: 0.20), Color(hex: 0xFFE7A6, opacity: 0)]),
                                                 center: c, startRadius: 0, endRadius: r))
                }
                for (x, y, s, ph) in Self.stars {
                    let tw = dimmed ? 0.5 : 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 1.3 + ph))
                    let p = CGPoint(x: x * size.width, y: y * size.height)
                    g.opacity = tw * 0.85
                    g.fill(Path(ellipseIn: CGRect(x: p.x - s, y: p.y - s, width: s * 2, height: s * 2)), with: .color(Color(hex: 0xFFF3D1)))
                }
                g.opacity = 1
                if let pool {
                    let c = CGPoint(x: pool.x * size.width, y: pool.y * size.height)
                    let rx = size.width * 0.62, ry = size.height * 0.16
                    g.fill(Path(ellipseIn: CGRect(x: c.x - rx, y: c.y - ry, width: rx * 2, height: ry * 2)),
                           with: .radialGradient(Gradient(colors: [Color(hex: 0xFFD682, opacity: 0.16), Color(hex: 0xFFD682, opacity: 0.05), Color(hex: 0xFFD682, opacity: 0)]),
                                                 center: c, startRadius: 0, endRadius: rx * 0.98))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct WatchRoot: View {
    @EnvironmentObject private var store: WatchStore
    @State private var page = WatchDemo.startPage

    var body: some View {
        if let p = store.payload {
            TabView(selection: $page) {
                MorningPage(p: p).tag(0)
                    .containerBackground(WTheme.sky_gradient, for: .tabView)
                WeekPage(p: p).tag(1)
                    .containerBackground(WTheme.sky_gradient, for: .tabView)
                BedtimePage(p: p).tag(2)
                    .containerBackground(WTheme.sky_gradient, for: .tabView)
            }
            .tabViewStyle(.verticalPage)
        } else {
            EmptyPage()
                .containerBackground(WTheme.sky_gradient, for: .navigation)
        }
    }
}

// MARK: Morning

/// Hero: big score top-left, last night's sleep under it, the capybara large in a pool of
/// moonlight bottom-right. Scrolling on (Digital Crown) shows the whole sentence.
struct MorningPage: View {
    let p: WatchPayload
    /// When the page appeared: drives the score count-up (once per visit).
    @State private var start = Date()
    /// When the capybara's wake-up started: a tap replays only this, the score stays put.
    @State private var capyStart = Date()

    private var lang: String { WT.lang(p) }
    private var celebrate: Bool { (p.score ?? 0) >= 85 }
    private var finalPose: CapyPose { celebrate ? .cheer : p.capyPose }
    private var sentence: String {
        p.line.isEmpty ? (p.asleepMinutes.map { WT.s("slept", lang, ["d": WT.duration($0, lang)]) } ?? "") : p.line
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ScrollView {
                VStack(spacing: 0) {
                    hero(w: w, h: h)
                        .frame(width: w, height: h)
                    if !sentence.isEmpty {
                        Text(sentence)
                            .font(.system(size: 17, weight: .medium, design: .rounded))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 6)
                            .padding(.bottom, 14)
                    }
                    Text(WT.s("seeWhy", lang))
                        .font(.system(size: 15, design: .rounded))
                        .foregroundStyle(WTheme.link)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 6)
                        .padding(.bottom, 10)
                }
            }
            .scrollIndicators(.hidden)
        }
        .background(NightSky(pool: UnitPoint(x: 0.62, y: 0.93)).ignoresSafeArea())
        .onAppear { start = Date(); capyStart = start }
    }

    @ViewBuilder
    private func hero(w: CGFloat, h: CGFloat) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { tl in
            let t = tl.date.timeIntervalSince(start)
            let fill = Ease.inOut((t - 2.3) / 1.6)
            ZStack(alignment: .topLeading) {
                CapyRigView(script: .morning(final: finalPose, celebrate: celebrate), start: capyStart, height: h * 0.56)
                    .frame(width: w * 0.92, height: h * 0.78)
                    .offset(x: w * 0.26, y: h * 0.24)

                VStack(alignment: .leading, spacing: 0) {
                    Text(WT.s("moonScore", lang))
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(WTheme.link)
                    if let score = p.score {
                        Text("\(Int((Double(score) * fill).rounded()))")
                            .font(.system(size: min(54, w * 0.30), weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(LinearGradient(colors: [WTheme.goldPale, WTheme.gold], startPoint: .top, endPoint: .bottom))
                            .shadow(color: WTheme.gold.opacity(0.45), radius: 6)
                            .contentTransition(.numericText())
                            .accessibilityLabel(WT.s("moonScore", lang) + " \(score)")
                        // Thin moonlight bar under the number.
                        ZStack(alignment: .leading) {
                            Capsule().fill(WTheme.track).frame(width: w * 0.30, height: 4)
                            Capsule().fill(LinearGradient(colors: [WTheme.goldPale, WTheme.goldDeep], startPoint: .leading, endPoint: .trailing))
                                .frame(width: w * 0.30 * CGFloat(Double(score) / 100 * fill), height: 4)
                        }
                        .padding(.top, 2)
                    } else {
                        Text(WT.s("noScore", lang))
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(width: w * 0.55, alignment: .leading)
                    }
                    if let m = p.asleepMinutes {
                        Text(WT.duration(m, lang))
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.top, 6)
                    }
                }
                .padding(.leading, 6)
                .padding(.top, 2)
                .opacity(Ease.smooth((t - 2.0) / 0.4))
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .contentShape(Rectangle())
            .onTapGesture { capyStart = Date() }      // tap: the capybara wakes up again; score and text stay
        }
    }
}

// MARK: Week

/// Seven moons on an arch over the capybara, oldest on the left, last night on the right.
struct WeekPage: View {
    let p: WatchPayload
    private var lang: String { WT.lang(p) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let moons = Array(p.moons.suffix(7))
            let r = w * 0.40
            let c = CGPoint(x: w / 2, y: h * 0.62)
            let moonSize = min(26, w * 0.14)
            ZStack {
                Text(WT.s("weekMoons", lang))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(WTheme.link)
                    .position(x: w / 2, y: h * 0.02)

                ForEach(Array(moons.enumerated()), id: \.offset) { i, f in
                    let n = max(1, moons.count - 1)
                    let a = Double.pi + Double.pi * (0.06 + 0.88 * Double(i) / Double(n))   // left → right over the top
                    let last = i == moons.count - 1
                    ZStack {
                        if last {
                            Circle().stroke(WTheme.gold, lineWidth: 1.5).frame(width: moonSize + 7, height: moonSize + 7)
                        }
                        MoonPhase(fraction: max(0, f), size: moonSize)
                            .opacity(f < 0 ? 0.35 : 1)
                    }
                    .position(x: c.x + CGFloat(cos(a)) * r, y: c.y + CGFloat(sin(a)) * r * 0.92)
                }

                CapyRigView(script: .loop(p.fullMoons >= 4 ? .cheer : .idle), start: .distantPast, height: h * 0.40, fx: false)
                    .frame(width: w * 0.62, height: h * 0.46)
                    .position(x: w / 2, y: h * 0.62)

                VStack(spacing: 0) {
                    if p.fullMoons > 0 {
                        Text("\(p.fullMoons)")
                            .font(.system(size: 30, weight: .heavy, design: .rounded))
                            .foregroundStyle(WTheme.gold)
                        + Text(" " + WT.s("fullMoonsUnit", lang))
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                    } else {
                        Text(WT.s("fullMoonsZero", lang))
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                    }
                }
                .frame(width: w * 0.92)
                .position(x: w / 2, y: h * 0.94)
            }
        }
        .background(NightSky(pool: UnitPoint(x: 0.5, y: 0.80)).ignoresSafeArea())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(WT.s("weekMoons", lang) + ", " + WT.s("fullMoons", lang, ["n": "\(p.fullMoons)"]))
    }
}

/// Same moon as the iPhone's weekly card (copied from the app's Capy.swift).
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
                lit.move(to: CGPoint(x: c.x, y: c.y - r))
                lit.addArc(center: c, radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
                let rx = abs(2 * k - 1) * r
                let steps = 24
                for i in 0...steps {
                    let a = Double.pi / 2 - Double(i) / Double(steps) * Double.pi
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

// MARK: Bedtime

struct BedtimePage: View {
    let p: WatchPayload
    @State private var start = Date()
    @State private var wentToBed: Double?

    private var lang: String { WT.lang(p) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            VStack(spacing: 0) {
                ZStack(alignment: .topLeading) {
                    CapyRigView(script: .bedtime(goToBed: wentToBed), start: start, height: h * 0.48)
                        .frame(width: w, height: h * 0.60)
                        .offset(x: wentToBed == nil && p.bedtimeTarget != nil ? w * 0.22 : 0)
                    if wentToBed == nil, let target = p.bedtimeTarget {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(WT.s("bedtime", lang))
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(WTheme.link)
                            Text(WT.clock(target))
                                .font(.system(size: min(34, w * 0.19), weight: .heavy, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(WTheme.gold)
                        }
                        .padding(.leading, 6)
                    }
                }
                .frame(height: h * 0.60)

                Spacer(minLength: 2)

                if wentToBed == nil {
                    Group {
                        if let r = p.bedtimeReminder {
                            Text(WT.s("reminderAt", lang, ["t": WT.clock(r)]))
                        } else {
                            Text(WT.s("reminderOff", lang))
                        }
                    }
                    .font(.system(size: 15, design: .rounded))
                    .foregroundStyle(WTheme.link)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)

                    Button {
                        wentToBed = Date().timeIntervalSince(start)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "moon.zzz.fill")
                            Text(WT.s("offToBed", lang))
                        }
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(WTheme.night)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(Capsule().fill(LinearGradient(colors: [WTheme.goldPale, WTheme.gold], startPoint: .top, endPoint: .bottom)))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 6)
                } else {
                    Text(WT.s("goodnight", lang))
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 12)
                        .transition(.opacity)
                }
            }
            .frame(width: w, height: h)
        }
        .animation(.easeInOut(duration: 0.4), value: wentToBed)
        .background(NightSky(pool: UnitPoint(x: 0.5, y: 0.55)).ignoresSafeArea())
        .onAppear { start = Date(); wentToBed = nil }
    }
}

// MARK: Empty

struct EmptyPage: View {
    var body: some View {
        let lang = WT.lang(nil)
        ScrollView {
            VStack(spacing: 8) {
                CapyRigView(script: .loop(.tuck), start: .distantPast, height: 92)
                    .frame(height: 104)
                Text(WT.s("openPhone", lang))
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .multilineTextAlignment(.center)
                Text(WT.s("lifestyle", lang))
                    .font(.system(size: 15)).foregroundStyle(WTheme.link)
                    .multilineTextAlignment(.center)
            }
        }
        .background(NightSky(pool: UnitPoint(x: 0.5, y: 0.35)).ignoresSafeArea())
    }
}
