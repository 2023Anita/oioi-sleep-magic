import WidgetKit
import SwiftUI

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
