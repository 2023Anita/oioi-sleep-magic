import WidgetKit
import SwiftUI

struct MoonEntry: TimelineEntry {
    let date: Date
    let snapshot: SharedSnapshot?
    let pose: CapyPose
}

struct MoonProvider: TimelineProvider {
    func placeholder(in context: Context) -> MoonEntry {
        MoonEntry(date: Date(), snapshot: SharedSnapshot(score: 86, line: "…", updated: Date()), pose: .stretch)
    }

    func getSnapshot(in context: Context, completion: @escaping (MoonEntry) -> Void) {
        let now = Date()
        completion(MoonEntry(date: now, snapshot: SharedSnapshot.load(), pose: CapyPose.forTime(now)))
    }

    /// One entry per hour for the next 12 hours so the art follows the time of day.
    func getTimeline(in context: Context, completion: @escaping (Timeline<MoonEntry>) -> Void) {
        let now = Date()
        let snap = SharedSnapshot.load()
        let cal = Calendar.current
        let start = cal.dateInterval(of: .hour, for: now)?.start ?? now
        var entries = [MoonEntry(date: now, snapshot: snap, pose: CapyPose.forTime(now))]
        for h in 1...12 {
            if let d = cal.date(byAdding: .hour, value: h, to: start) {
                entries.append(MoonEntry(date: d, snapshot: snap, pose: CapyPose.forTime(d)))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct MoonWidgetView: View {
    var entry: MoonEntry

    private var night: Bool { entry.pose == .sleep }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Image(entry.pose.imageName)
                .resizable()
                .scaledToFit()
                .frame(width: 70, height: 70)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .offset(x: 6, y: 6)
                .opacity(0.95)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(entry.snapshot?.score.map(String.init) ?? "–")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.97, green: 0.86, blue: 0.58))
                    Image(systemName: "moon.fill").font(.system(size: 11))
                        .foregroundStyle(Color(red: 0.95, green: 0.79, blue: 0.42))
                }
                Text(LS("Moonlight charge"))
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.7))
                Text(entry.snapshot?.line ?? LS("Open OiOi Sleep Magic to see today's line."))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(4)
                    .padding(.trailing, 30)
                    .padding(.top, 4)
            }
        }
        .containerBackground(for: .widget) {
            LinearGradient(colors: night
                           ? [Color(red: 0.05, green: 0.08, blue: 0.19), Color(red: 0.12, green: 0.17, blue: 0.35)]
                           : [Color(red: 0.09, green: 0.13, blue: 0.24), Color(red: 0.36, green: 0.42, blue: 0.62)],
                           startPoint: .top, endPoint: .bottom)
        }
    }
}

struct MoonWidget: Widget {
    let kind = "OiOiSleepMagicMoon"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: MoonProvider()) { entry in
            MoonWidgetView(entry: entry)
        }
        .configurationDisplayName(Text(LS("Moonlight charge")))
        .description(Text(LS("Last night's score and line, with the capybara for the time of day.")))
        .supportedFamilies([.systemSmall])
    }
}

@main
struct SleepMagicWidgetsBundle: WidgetBundle {
    init() {
        AppLocalization.install()
    }

    var body: some Widget {
        MoonWidget()
    }
}
