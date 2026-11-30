import SwiftUI

/// Data for the moon-phase week card, shared by the screen and the exported image.
struct WeekCardData {
    struct Night: Identifiable {
        var id: Date { day }
        var day: Date
        var minutes: Double?
        var fraction: Double
    }
    var nights: [Night]
    var rangeText: String
    var summary: String
    var sri: String?
    var sriSub: String?
    var exercise: String?
    var exerciseSub: String?
    var daylight: String?
    var daylightSub: String?

    @MainActor
    static func make(_ w: WeeklyReport, model: AppModel) -> WeekCardData {
        let f = model.formatter
        let e = model.engine
        let band = e.durationBand(age: e.effectiveAge(model.snapshot.age).age)
        let full = band.minMinutes + 60
        let nights = w.days.map { d -> Night in
            let m = w.nights[d]?.asleepMinutes
            return Night(day: d, minutes: m, fraction: m.map { min(1, max(0.08, $0 / full)) } ?? 0)
        }
        let range = (w.days.first.map(Presentation.shortDate) ?? "") + " – " + (w.days.last.map(Presentation.shortDate) ?? "")
        let summary = w.averageAsleepMinutes.map { LS("Average {duration} a night").filled(["duration": f.duration($0)]) }
            ?? LS("Not enough sleep data this week yet.")
        var d = WeekCardData(nights: nights, rangeText: range, summary: summary)
        if let s = w.sriValue {
            d.sri = "\(Int(min(100, max(0, s)).rounded()))"
            if let p = w.sriPrevious {
                let change = Int(min(100, max(0, s)).rounded()) - Int(min(100, max(0, p)).rounded())
                d.sriSub = LS("{change} vs last week").filled(["change": f.format(.signedInt(change))])
            } else {
                d.sriSub = LS("Compared with you only")
            }
        }
        if let ex = w.exerciseMinutes {
            d.exercise = "\(Int(ex.rounded()))"
            d.exerciseSub = LS("WHO suggests 150–300")
        }
        if let dl = w.daylightAverage {
            d.daylight = "\(Int(dl.rounded()))"
            if let p = w.daylightPreviousAverage {
                d.daylightSub = LS("{change} min vs last week").filled(["change": f.format(.signedInt(Int((dl - p).rounded())))])
            }
        }
        return d
    }
}

struct WeeklyView: View {
    @EnvironmentObject private var model: AppModel
    @State private var why: WhyItem?
    @State private var exported: Image?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                hero
                if let w = model.weekly {
                    let data = WeekCardData.make(w, model: model)
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(LS("This week's moons")).font(.system(size: 30, weight: .heavy))
                            Text(data.rangeText).font(.system(size: 14)).foregroundStyle(Theme.cream.opacity(0.75))
                        }
                        Text(data.summary)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Theme.gold)
                        moonRow(data)
                        stats(data)
                        if let r = model.insight(w.sri) { insightRow(r, art: "PoseStretch") }
                        if let j = model.insight(w.jetlag) { insightRow(j, art: "PoseWake") }
                        shareButton(data)
                    }
                    .foregroundStyle(Theme.cream)
                    .padding(.horizontal, 16)
                }
                NoticeFooter(notices: model.notices)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
            }
        }
        .scrollIndicators(.hidden)
        .background(WashiBackground())
        .ignoresSafeArea(edges: .top)
        .sheet(item: $why) { WhySheet(item: $0).environmentObject(model) }
        .task(id: model.refreshCount) { await MainActor.run { render() } }
    }

    private var hero: some View {
        ZStack(alignment: .topLeading) {
            Image("WeeklyHero")
                .resizable()
                .scaledToFill()
                .frame(height: 330)
                .frame(maxWidth: .infinity)
                .clipped()
                .overlay(LinearGradient(colors: [.clear, .clear, Theme.night], startPoint: .top, endPoint: .bottom))
                .accessibilityHidden(true)
            (Text("OiOi ").foregroundStyle(Theme.gold).fontWeight(.bold) + Text(LS("Sleep Magic")) + Text(" · ") + Text(LS("Weekly")))
                .font(.system(size: 14))
                .foregroundStyle(Theme.cream)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(Theme.night.opacity(0.55)))
                .overlay(Capsule().strokeBorder(Theme.gold.opacity(0.45), lineWidth: 1))
                .padding(.top, 60).padding(.leading, 18)
        }
        .frame(height: 330)
    }

    private func moonRow(_ d: WeekCardData) -> some View {
        HStack(spacing: 0) {
            ForEach(d.nights) { n in
                VStack(spacing: 8) {
                    MoonPhase(fraction: n.fraction, size: 34)
                    Text(n.minutes.map { WeeklyView.hm($0) } ?? "–")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                    Text(Presentation.weekdayShort(n.day))
                        .font(.system(size: 12)).foregroundStyle(Theme.cream.opacity(0.65))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .glassCard(radius: 26, padding: 12)
    }

    static func hm(_ minutes: Double) -> String {
        let m = Int(minutes.rounded())
        return "\(m / 60)h\(String(format: "%02d", m % 60))"
    }

    private func stats(_ d: WeekCardData) -> some View {
        HStack(spacing: 10) {
            if let s = d.sri { stat(LS("Regularity"), s, "/100", d.sriSub) }
            if let e = d.exercise { stat(LS("Exercise"), e, LS("min"), d.exerciseSub) }
            if let dl = d.daylight { stat(LS("Daylight / day"), dl, LS("min"), d.daylightSub) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func stat(_ title: String, _ value: String, _ unit: String, _ sub: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 12)).foregroundStyle(Theme.cream.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.8)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value).font(Theme.number(26)).foregroundStyle(Theme.goldLight)
                Text(unit).font(.system(size: 12)).foregroundStyle(Theme.cream.opacity(0.75))
            }
            if let sub { Text(sub).font(.system(size: 11)).foregroundStyle(Theme.cream.opacity(0.65)).lineLimit(2) }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .glassCard(radius: 22, padding: 12)
    }

    private func insightRow(_ i: Insight, art: String) -> some View {
        Button { why = .insight(i) } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(art).resizable().scaledToFit().frame(width: 50, height: 60).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(Presentation.ruleName(Presentation.ruleKey(i.result.state)))
                        .font(.system(size: 12)).foregroundStyle(Theme.cream.opacity(0.75))
                    Text(i.line).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.cream)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    WhyLink()
                }
                Spacer(minLength: 0)
            }
            .glassCard()
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func shareButton(_ d: WeekCardData) -> some View {
        if let img = exported {
            ShareLink(item: img, preview: SharePreview(LS("This week's moons"), image: img)) {
                Label(LS("Share this week's card"), systemImage: "square.and.arrow.up")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.night)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(Theme.gold))
            }
        }
    }

    @MainActor
    private func render() {
        guard let w = model.weekly else { return }
        let data = WeekCardData.make(w, model: model)
        let card = WeeklyShareCard(data: data)
            .environment(\.locale, AppLocalization.locale)
        let r = ImageRenderer(content: card)
        r.scale = 3
        if let ui = r.uiImage { exported = Image(uiImage: ui) }
    }
}

/// The exported 1080 × 1440 week card (360 × 480 pt at 3×). Plain fills only, so it renders
/// the same in ImageRenderer as on screen.
struct WeeklyShareCard: View {
    var data: WeekCardData

    var body: some View {
        ZStack(alignment: .topLeading) {
            Theme.night
            VStack(alignment: .leading, spacing: 0) {
                Image("WeeklyHero")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 360, height: 200)
                    .clipped()
                    .overlay(LinearGradient(colors: [.clear, Theme.night], startPoint: .center, endPoint: .bottom))
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(LS("This week's moons")).font(.system(size: 22, weight: .heavy))
                        Text(data.rangeText).font(.system(size: 11)).opacity(0.75)
                    }
                    Text(data.summary).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.gold)
                    HStack(spacing: 0) {
                        ForEach(data.nights) { n in
                            VStack(spacing: 4) {
                                MoonPhase(fraction: n.fraction, size: 24)
                                Text(n.minutes.map { WeeklyView.hm($0) } ?? "–").font(.system(size: 10, weight: .bold, design: .rounded))
                                Text(Presentation.weekdayShort(n.day)).font(.system(size: 9)).opacity(0.65)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.07)))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.white.opacity(0.15)))
                    HStack(spacing: 6) {
                        if let s = data.sri { tile(LS("Regularity"), s, "/100", data.sriSub) }
                        if let e = data.exercise { tile(LS("Exercise"), e, LS("min"), data.exerciseSub) }
                        if let d = data.daylight { tile(LS("Daylight / day"), d, LS("min"), data.daylightSub) }
                    }
                    Spacer(minLength: 0)
                    HStack {
                        Text("Made by Lixin Yin · OiOi").font(.system(size: 10)).opacity(0.7)
                        Spacer()
                        Seal().scaleEffect(0.8)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 12)
            }
            Image("WashiTile").resizable(resizingMode: .tile).opacity(0.06).allowsHitTesting(false)
        }
        .foregroundStyle(Theme.cream)
        .frame(width: 360, height: 480)
    }

    private func tile(_ t: String, _ v: String, _ u: String, _ sub: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t).font(.system(size: 9)).opacity(0.8).lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(v).font(Theme.number(17)).foregroundStyle(Theme.goldLight)
                Text(u).font(.system(size: 9)).opacity(0.75)
            }
            if let sub { Text(sub).font(.system(size: 8)).opacity(0.65).lineLimit(2) }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.white.opacity(0.15)))
    }
}
