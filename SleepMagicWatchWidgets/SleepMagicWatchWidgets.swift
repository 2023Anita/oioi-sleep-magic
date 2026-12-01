import SwiftUI
import WidgetKit

struct MoonEntry: TimelineEntry {
    let date: Date
    let payload: WatchPayload?
}

struct MoonProvider: TimelineProvider {
    func placeholder(in context: Context) -> MoonEntry { MoonEntry(date: Date(), payload: Self.sample) }

    func getSnapshot(in context: Context, completion: @escaping (MoonEntry) -> Void) {
        completion(MoonEntry(date: Date(), payload: WatchPayload.load() ?? Self.sample))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MoonEntry>) -> Void) {
        // The art changes with the hour (asleep at night), so one entry per hour for 12 hours.
        let p = WatchPayload.load()
        let cal = Calendar.current
        let now = Date()
        let top = cal.dateInterval(of: .hour, for: now)?.start ?? now
        let entries = (0..<12).map { i in
            MoonEntry(date: i == 0 ? now : cal.date(byAdding: .hour, value: i, to: top) ?? now, payload: p)
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    static let sample = WatchPayload(score: 96, line: "", asleepMinutes: 444, pose: CapyPose.stretch.rawValue,
                                     moons: [1, 1, 0.8, 1, 1, 1, 1], bedtimeTarget: 23 * 60, bedtimeReminder: 22 * 60 + 30,
                                     lang: WT.lang(nil), updated: Date())
}

/// Small art for complications: asleep at night, otherwise last night's pose.
func complicationArt(_ p: WatchPayload?, at date: Date) -> String {
    let h = Calendar.current.component(.hour, from: date)
    if h >= 21 || h < 6 { return "PoseTuck" }
    guard let p else { return "PoseIdle" }
    if (p.score ?? 0) >= 85 { return "PoseCheer" }
    switch p.capyPose {
    case .stretch: return "PoseStretch"
    case .wake: return "PoseWake"
    case .tired: return "PoseTired"
    case .tuck, .sleep: return "PoseTuck"
    default: return "PoseIdle"
    }
}

struct MoonComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: MoonEntry

    private let gold = Color(red: 0.949, green: 0.788, blue: 0.420)
    private var p: WatchPayload? { entry.payload }
    private var lang: String { WT.lang(p) }
    private var scoreText: String { p?.score.map(String.init) ?? "–" }
    private var fraction: Double { Double(p?.score ?? 0) / 100 }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: fraction) {
                Image(systemName: "moon.fill")
            } currentValueLabel: {
                Text(scoreText).font(.system(.title3, design: .rounded).weight(.bold))
            }
            .gaugeStyle(.accessoryCircular)
            .tint(gold)
            .widgetAccentable()
        case .accessoryCorner:
            Image(systemName: "moon.stars.fill")
                .font(.title2)
                .widgetAccentable()
                .widgetLabel {
                    Gauge(value: fraction) { Text("OiOi") } currentValueLabel: { Text(scoreText) }
                        .tint(gold)
                }
        case .accessoryInline:
            if let p, let m = p.asleepMinutes {
                Label("\(WT.shortDuration(m)) · \(scoreText)", systemImage: "moon.stars.fill")
            } else {
                Label("OiOi · \(scoreText)", systemImage: "moon.stars.fill")
            }
        default:
            HStack(spacing: 6) {
                Image(complicationArt(p, at: entry.date))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 40, height: 48)
                VStack(alignment: .leading, spacing: 1) {
                    Text("OiOi").font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                    Text(p?.asleepMinutes.map { "\(WT.shortDuration($0)) · \(scoreText)" } ?? scoreText)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(gold)
                        .widgetAccentable()
                    Text(p.map { WT.s("fullMoonsShort", lang, ["n": "\($0.fullMoons)"]) } ?? WT.s("openPhone", lang))
                        .font(.system(size: 12, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

struct MoonComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "sm.watch.moon", provider: MoonProvider()) { entry in
            MoonComplicationView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("OiOi Sleep")
        .description(WT.s("moonScore", WT.lang(nil)))
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryCorner, .accessoryInline])
    }
}

@main
struct SleepMagicWatchWidgetBundle: WidgetBundle {
    var body: some Widget {
        MoonComplication()
    }
}
