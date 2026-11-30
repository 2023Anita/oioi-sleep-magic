import SwiftUI
import SwiftData

struct TodayView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var showSettings: Bool

    @State private var why: WhyItem?
    // Opening animation state (see design/today_anim.html).
    @State private var didAnimate = false
    @State private var fade: Double = 1
    @State private var heroScale: CGFloat = 1.08
    @State private var scoreShown = false
    @State private var ring: Double = 0
    @State private var typed: Int = .max
    @State private var hillsShown = false
    @State private var hillRise: [Double] = [0, 0, 0]
    @State private var stars: Double = 0
    @State private var cardsShown = false
    @State private var roll: Double = 0
    @State private var sparkle = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                VStack(spacing: 14) {
                    if let d = model.daily, d.night != nil || !d.allResults.isEmpty {
                        scoreCard(d)
                        if let n = d.night, let p = HillProfile.make(night: n) { hillsCard(n, p) }
                        metricGrid(d)
                        if let b = model.insight(d.body) { bodyCard(b, d) }
                    } else if model.hasLoadedOnce {
                        emptyCard
                    } else {
                        ProgressView().tint(Theme.gold).padding(40)
                    }
                    NoticeFooter(notices: model.notices)
                        .padding(.bottom, 24)
                }
                .padding(.horizontal, 16)
                .padding(.top, -120)
            }
        }
        .scrollIndicators(.hidden)
        .background(WashiBackground())
        .ignoresSafeArea(edges: .top)
        .refreshable {
            await model.refresh(context: context)
            if !reduceMotion {
                withAnimation(.spring(response: 0.9, dampingFraction: 0.7)) { roll += 360 }
            }
        }
        .overlay(Theme.deepNight.opacity(fade).ignoresSafeArea().allowsHitTesting(false))
        .sheet(item: $why) { WhySheet(item: $0).environmentObject(model) }
        .onAppear { if model.hasLoadedOnce { runOpening() } }
        .onChange(of: model.hasLoadedOnce) { _, loaded in if loaded { runOpening() } }
    }

    // MARK: Hero

    private var hero: some View {
        ZStack(alignment: .top) {
            Image("TodayHero")
                .resizable()
                .scaledToFill()
                .frame(height: 470)
                .frame(maxWidth: .infinity)
                .scaleEffect(heroScale, anchor: UnitPoint(x: 0.5, y: 0.4))
                .clipped()
                .overlay(
                    LinearGradient(stops: [
                        .init(color: Theme.night.opacity(0.6), location: 0),
                        .init(color: Theme.night.opacity(0.25), location: 0.16),
                        .init(color: Theme.night.opacity(0), location: 0.3),
                        .init(color: Theme.night.opacity(0), location: 0.62),
                        .init(color: Theme.night, location: 1),
                    ], startPoint: .top, endPoint: .bottom)
                )
                .accessibilityHidden(true)
            Sparkles(count: 26, intensity: fade < 0.5 ? 1 : 0)
                .frame(height: 360)
                .padding(.top, 60)
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    (Text("OiOi ").foregroundStyle(Theme.gold).fontWeight(.bold) + Text(LS("Sleep Magic")))
                        .font(.system(size: 13))
                        .tracking(1)
                        .shadow(color: .black.opacity(0.45), radius: 3, y: 1)
                    Text(Presentation.dateTitle(model.now))
                        .font(.system(size: 26, weight: .bold))
                        .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                }
                .foregroundStyle(Theme.cream)
                Spacer()
                Button { showSettings = true } label: { Seal() }
                    .accessibilityLabel(LS("Settings"))
            }
            .padding(.horizontal, 22)
            .padding(.top, 72)
        }
        .frame(height: 470)
    }

    // MARK: Score

    private func scoreCard(_ d: DailyReport) -> some View {
        let main = model.insight(d.sleepDuration)
        let line = main?.line ?? LS("Not enough sleep data from last night yet.")
        let shownLine = typed >= line.count ? line : String(line.prefix(typed)) + (typed > 0 ? "▍" : "")
        return HStack(alignment: .center, spacing: 16) {
            Button {
                if let s = d.score { why = .score(s) }
            } label: {
                ZStack {
                    MoonRing(progress: ring, score: d.score?.value, label: LS("Moonlight charge"))
                    if sparkle { Sparkles(count: 14, intensity: 1, seed: 3).frame(width: 150, height: 150) }
                }
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 8) {
                Text(shownLine)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Theme.cream)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                if let main {
                    Button { why = .insight(main) } label: { WhyLink() }
                        .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .glassCard()
        .overlay(alignment: .topTrailing) {
            PoseView(pose: model.pose, height: 64, roll: roll)
                .offset(x: -6, y: -46)
        }
        .opacity(scoreShown ? 1 : 0)
        .offset(y: scoreShown ? 0 : 40)
    }

    // MARK: Hills

    private func hillsCard(_ n: NightSummary, _ p: HillProfile) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(LS("Last night's hills")).font(.system(size: 15, weight: .bold))
                Spacer()
                Text("\(Presentation.clock(p.start)) → \(Presentation.clock(p.end))")
                    .font(.system(size: 13)).foregroundStyle(Theme.cream.opacity(0.7))
            }
            HillsView(profile: p, rise: hillRise, stars: stars)
                .frame(height: 96)
            legend(n)
        }
        .foregroundStyle(Theme.cream)
        .glassCard(radius: 28, padding: 14)
        .opacity(hillsShown ? 1 : 0)
        .offset(y: hillsShown ? 0 : 40)
    }

    private func legend(_ n: NightSummary) -> some View {
        let f = model.formatter
        var items: [(Color, String)] = []
        if n.hasStages {
            items.append((Theme.deep, LS("Deep") + " " + f.duration(n.deepMinutes)))
            items.append((Theme.rem, "REM " + f.duration(n.remMinutes)))
            items.append((Theme.core, LS("Core") + " " + f.duration(n.coreMinutes)))
        } else {
            items.append((Theme.core, LS("Asleep") + " " + f.duration(n.asleepMinutes)))
        }
        if let a = n.awakenings {
            items.append((Theme.gold, LS("Awake {count}×").filled(["count": "\(a)"])))
        }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { legendItems(items) }
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)],
                      alignment: .leading, spacing: 4) { legendItems(items) }
        }
        .font(.system(size: 11))
        .foregroundStyle(Theme.cream.opacity(0.85))
    }

    @ViewBuilder
    private func legendItems(_ items: [(Color, String)]) -> some View {
        ForEach(Array(items.enumerated()), id: \.offset) { _, it in
            HStack(spacing: 4) {
                Circle().fill(it.0).frame(width: 8, height: 8)
                Text(it.1).lineLimit(1)
            }
        }
    }

    // MARK: Metric cards

    private struct CardSpec: Identifiable {
        var id: String
        var title: String
        var value: String
        var unit: String
        var insight: Insight?
        var caption: String?
        var art: String?
    }

    private func cards(_ d: DailyReport) -> [CardSpec] {
        let f = model.formatter
        var out: [CardSpec] = []
        if let n = d.night, n.hasStages {
            let deep = Presentation.bigDuration(n.deepMinutes)
            out.append(CardSpec(id: "deep", title: LS("Deep sleep fast-charge"), value: deep.0, unit: deep.1,
                                insight: model.insight(d.deep), art: "SpotDeep"))
            let rem = Presentation.bigDuration(n.remMinutes)
            out.append(CardSpec(id: "rem", title: LS("REM night cinema"), value: rem.0, unit: rem.1,
                                insight: model.insight(d.rem),
                                caption: n.remShare.map { LS("{pct} of the night").filled(["pct": f.format(.percent(($0 * 100).rounded()))]) },
                                art: "SpotREM"))
        }
        if let s = d.stepsYesterday {
            out.append(CardSpec(id: "steps", title: LS("Steps yesterday"), value: f.grouped(Int(s.rounded())), unit: LS("steps"),
                                insight: model.insight(d.steps), art: "SpotSteps"))
        }
        if let dl = d.daylightMinutes {
            let isToday = d.daylightDay.map { Calendar.current.isDate($0, inSameDayAs: d.day) } ?? false
            out.append(CardSpec(id: "sun", title: isToday ? LS("Daylight today") : LS("Daylight yesterday"),
                                value: "\(Int(dl.rounded()))", unit: LS("min"), insight: model.insight(d.daylight), art: "SpotSun"))
        }
        if let n = d.night, let eff = n.efficiency {
            out.append(CardSpec(id: "eff", title: LS("Sleep efficiency"), value: "\(Int((eff * 100).rounded()))", unit: "%",
                                insight: model.insight(d.efficiency),
                                caption: n.inBedMinutes.map { LS("{time} in bed").filled(["time": f.duration($0)]) }))
        }
        if let n = d.night, let a = n.awakenings {
            out.append(CardSpec(id: "wake", title: LS("Night awakenings"), value: "\(a)", unit: LS("times"),
                                insight: model.insight(d.awakenings), caption: LS("Longer than 5 minutes")))
        }
        if let ex = d.exerciseWeekMinutes {
            out.append(CardSpec(id: "ex", title: LS("Exercise, last 7 days"), value: "\(Int(ex.rounded()))", unit: LS("min"),
                                insight: model.insight(d.exercise)))
        }
        if let rhr = d.restingHRRecent {
            out.append(CardSpec(id: "rhr", title: LS("Resting heart rate"), value: "\(Int(rhr.rounded()))", unit: "bpm",
                                insight: model.insight(d.restingHR), caption: LS("7-day average")))
        }
        if let hrv = d.hrvRecent {
            out.append(CardSpec(id: "hrv", title: "HRV", value: "\(Int(hrv.rounded()))", unit: "ms", caption: LS("7-day average")))
        }
        if let rr = d.respiratoryRecent {
            out.append(CardSpec(id: "resp", title: LS("Respiratory rate"), value: f.decimal(rr, 1), unit: LS("/min"),
                                caption: LS("7-day average")))
        }
        if let t = d.wristTempDelta {
            out.append(CardSpec(id: "temp", title: LS("Wrist temperature"),
                                value: f.format(.measure(t, decimals: 1, unit: .celsiusDelta)), unit: "",
                                caption: LS("vs. your usual · not for medical use")))
        }
        if let o = d.oxygenRecent {
            out.append(CardSpec(id: "spo2", title: LS("Blood oxygen"), value: "\(Int(o.rounded()))", unit: "%",
                                caption: LS("Apple Watch reading · not for medical use")))
        }
        return out
    }

    private func metricGrid(_ d: DailyReport) -> some View {
        let specs = cards(d)
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(Array(specs.enumerated()), id: \.element.id) { idx, spec in
                metricCard(spec)
                    .opacity(cardsShown ? 1 : 0)
                    .offset(y: cardsShown ? 0 : 50)
                    .scaleEffect(cardsShown ? 1 : 0.96)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.6).delay(Double(idx) * 0.07), value: cardsShown)
            }
        }
    }

    private func metricCard(_ s: CardSpec) -> some View {
        Button {
            if let i = s.insight { why = .insight(i) }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(s.title)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.cream.opacity(0.8))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(s.value).font(Theme.number(26)).foregroundStyle(Theme.cream)
                    if !s.unit.isEmpty {
                        Text(s.unit).font(.system(size: 13)).foregroundStyle(Theme.cream.opacity(0.8))
                    }
                }
                if let i = s.insight {
                    Text(i.line)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.gold)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                } else if let c = s.caption {
                    Text(c)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.cream.opacity(0.6))
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                if let art = s.art {
                    HStack {
                        Spacer()
                        Image(art)
                            .resizable()
                            .scaledToFit()
                            .frame(height: 70)
                            .accessibilityHidden(true)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: s.art == nil ? 120 : 196, alignment: .topLeading)
            .glassCard(radius: 26, padding: 12)
        }
        .buttonStyle(.plain)
        .accessibilityHint(s.insight == nil ? "" : LS("Why am I saying this?"))
    }

    // MARK: Body signals

    private func bodyCard(_ b: Insight, _ d: DailyReport) -> some View {
        Button { why = .insight(b) } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(b.result.state == "B1.different" ? "PoseWake" : "PoseStretch")
                    .resizable().scaledToFit().frame(width: 54, height: 64)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(LS("Body signals")).font(.system(size: 13)).foregroundStyle(Theme.cream.opacity(0.8))
                    Text(b.line).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.cream)
                        .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                    WhyLink()
                }
                Spacer(minLength: 0)
            }
            .glassCard()
        }
        .buttonStyle(.plain)
        .opacity(cardsShown ? 1 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.6).delay(0.5), value: cardsShown)
    }

    // MARK: Empty

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image("PoseSleep").resizable().scaledToFit().frame(width: 86).accessibilityHidden(true)
                Text(LS("No sleep data yet"))
                    .font(.system(size: 18, weight: .bold))
            }
            Text(HealthService.isAvailable
                 ? LS("Wear your Apple Watch to bed, or turn on Sleep in the Health app. If you skipped a permission, you can allow it in Settings → Health → Data Access & Devices → OiOi Sleep Magic.")
                 : LS("Apple Health is not available on this device."))
                .font(.system(size: 14))
                .foregroundStyle(Theme.cream.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.cream)
        .glassCard()
        .onAppear { fade = 0; scoreShown = true; cardsShown = true }
    }

    // MARK: Opening animation (~2 s)

    private func runOpening() {
        guard !didAnimate else { return }
        didAnimate = true
        let line = model.insight(model.daily?.sleepDuration)?.line ?? ""
        let score = Double(model.daily?.score?.value ?? 0) / 100
        let met = model.daily?.sleepDuration?.state == "S1.ok"
        if reduceMotion {
            fade = 0; heroScale = 1; scoreShown = true; ring = score; typed = .max
            hillsShown = true; hillRise = [1, 1, 1]; stars = 1; cardsShown = true
            return
        }
        typed = 0
        withAnimation(.easeOut(duration: 0.6)) { fade = 0 }
        withAnimation(.easeOut(duration: 1.6)) { heroScale = 1 }
        withAnimation(.easeOut(duration: 0.6).delay(0.3)) { scoreShown = true }
        withAnimation(.easeOut(duration: 1.1).delay(0.45)) { ring = score }
        withAnimation(.easeOut(duration: 0.6).delay(0.9)) { hillsShown = true }
        for (i, delay) in [1.0, 1.15, 1.3].enumerated() {
            withAnimation(.easeOut(duration: 0.7).delay(delay)) { hillRise[i] = 1 }
        }
        withAnimation(.easeIn(duration: 0.8).delay(1.4)) { stars = 1 }
        withAnimation(.easeOut(duration: 0.1).delay(1.1)) { cardsShown = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            let count = line.count
            let step = UInt64(max(12_000_000, min(30_000_000, 900_000_000 / max(1, count))))
            for i in 0...count {
                typed = i
                try? await Task.sleep(nanoseconds: step)
            }
            typed = .max
            if met {
                withAnimation(.easeIn(duration: 0.4)) { sparkle = true }
                try? await Task.sleep(nanoseconds: 2_600_000_000)
                withAnimation(.easeOut(duration: 0.8)) { sparkle = false }
            }
        }
    }
}
