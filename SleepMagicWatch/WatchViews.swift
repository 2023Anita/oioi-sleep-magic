import SwiftUI

enum WTheme {
    static let night = Color(hex: 0x16213D)
    static let sky = Color(hex: 0x2E3A78)
    static let gold = Color(hex: 0xF2C96B)
    static let goldPale = Color(hex: 0xFFE7A6)
    static let goldDeep = Color(hex: 0xE9A93F)
    static let link = Color(hex: 0xBFD0F2)
    static let rem = Color(hex: 0x9A86D9)
    static let track = Color(hex: 0x2C3768)

    static var background: some View {
        RadialGradient(colors: [sky, night], center: UnitPoint(x: 0.7, y: 0), startRadius: 0, endRadius: 260)
            .ignoresSafeArea()
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

struct WatchRoot: View {
    @EnvironmentObject private var store: WatchStore

    var body: some View {
        if let p = store.payload {
            TabView {
                MorningPage(p: p)
                WeekPage(p: p)
                BedtimePage(p: p)
            }
            .tabViewStyle(.verticalPage)
        } else {
            EmptyPage()
        }
    }
}

// MARK: Morning

struct MorningPage: View {
    let p: WatchPayload
    @State private var start = Date()

    private var lang: String { WT.lang(p) }
    private var celebrate: Bool { (p.score ?? 0) >= 85 }
    private var finalPose: CapyPose { celebrate ? .cheer : p.capyPose }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let ring = w * 0.62
            TimelineView(.animation(minimumInterval: 1.0 / 30)) { tl in
                let t = tl.date.timeIntervalSince(start)
                let fill = Ease.inOut((t - 2.3) / 2.0)
                VStack(spacing: 2) {
                    ZStack {
                        Circle().stroke(WTheme.track, lineWidth: 7)
                        Circle()
                            .trim(from: 0, to: CGFloat(Double(p.score ?? 0) / 100 * fill))
                            .stroke(AngularGradient(colors: [WTheme.goldPale, WTheme.goldDeep, WTheme.goldPale], center: .center),
                                    style: StrokeStyle(lineWidth: 7, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        CapyRigView(script: .morning(final: finalPose, celebrate: celebrate), start: start, height: ring * 0.62)
                            .frame(width: ring * 1.15, height: ring * 0.95)
                            .offset(y: -ring * 0.04)
                    }
                    .frame(width: ring, height: ring)

                    if let score = p.score {
                        Text("\(Int((Double(score) * fill).rounded()))")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(WTheme.gold)
                            .opacity(Ease.smooth((t - 2.3) / 0.3))
                            .accessibilityLabel(WT.s("moonScore", lang) + " \(score)")
                    } else {
                        Text(WT.s("noScore", lang)).font(.footnote).foregroundStyle(WTheme.link)
                    }
                    Text(p.line.isEmpty ? (p.asleepMinutes.map { WT.s("slept", lang, ["d": WT.duration($0, lang)]) } ?? "") : p.line)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .minimumScaleFactor(0.75)
                        .opacity(Ease.smooth((t - 3.0) / 0.6))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 4)
        .background(WTheme.background)
        .contentShape(Rectangle())
        .onTapGesture { start = Date() }          // tap to watch it wake up again
        .onAppear { start = Date() }
    }
}

// MARK: Week

struct WeekPage: View {
    let p: WatchPayload
    private var lang: String { WT.lang(p) }

    var body: some View {
        VStack(spacing: 10) {
            Text(WT.s("weekMoons", lang))
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .foregroundStyle(WTheme.gold)
            HStack(spacing: 4) {
                ForEach(Array(p.moons.enumerated()), id: \.offset) { _, f in
                    MoonPhase(fraction: max(0, f), size: 19)
                        .opacity(f < 0 ? 0.35 : 1)
                }
            }
            Text(WT.s("fullMoons", lang, ["n": "\(p.fullMoons)"]))
                .font(.system(size: 15, weight: .semibold, design: .rounded))
            CapyRigView(script: .loop(.idle), start: .distantPast, height: 70, fx: false)
                .frame(height: 76)
            Text(WT.s("seeWhy", lang)).font(.system(size: 11)).foregroundStyle(WTheme.rem)
        }
        .frame(maxWidth: .infinity)
        .background(WTheme.background)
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

// MARK: Bedtime

struct BedtimePage: View {
    let p: WatchPayload
    @State private var start = Date()
    @State private var wentToBed: Double?

    private var lang: String { WT.lang(p) }

    var body: some View {
        VStack(spacing: 4) {
            CapyRigView(script: .bedtime(goToBed: wentToBed), start: start, height: 88)
                .frame(height: 96)
            if wentToBed == nil {
                if let target = p.bedtimeTarget {
                    Text(WT.s("bedtime", lang) + "  " + WT.clock(target))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(WTheme.gold)
                    if let r = p.bedtimeReminder {
                        Text(WT.s("reminderAt", lang, ["t": WT.clock(r)]))
                            .font(.system(size: 13)).foregroundStyle(WTheme.link)
                    }
                } else {
                    Text(WT.s("reminderOff", lang))
                        .font(.system(size: 13)).foregroundStyle(WTheme.link)
                        .multilineTextAlignment(.center)
                }
                Button(WT.s("offToBed", lang)) {
                    wentToBed = Date().timeIntervalSince(start)
                }
                .tint(WTheme.gold)
                .foregroundStyle(WTheme.night)
                .font(.system(size: 15, weight: .bold, design: .rounded))
            } else {
                Text(WT.s("goodnight", lang))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: wentToBed)
        .frame(maxWidth: .infinity)
        .background(WTheme.background)
        .onAppear { start = Date(); wentToBed = nil }
    }
}

// MARK: Empty

struct EmptyPage: View {
    var body: some View {
        let lang = WT.lang(nil)
        ScrollView {
            VStack(spacing: 8) {
                CapyRigView(script: .loop(.tuck), start: .distantPast, height: 70)
                    .frame(height: 84)
                Text(WT.s("openPhone", lang))
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .multilineTextAlignment(.center)
                Text(WT.s("lifestyle", lang))
                    .font(.system(size: 11)).foregroundStyle(WTheme.link)
                    .multilineTextAlignment(.center)
            }
        }
        .background(WTheme.background)
    }
}
