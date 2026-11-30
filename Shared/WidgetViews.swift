import SwiftUI
import WidgetKit

// The small Home Screen widget's view. Lives in Shared so the app's Debug demo can draw it
// for screenshots; the widget extension supplies the timeline.

struct MoonEntry: TimelineEntry {
    let date: Date
    let snapshot: SharedSnapshot?
    let pose: CapyPose
}

struct MoonWidgetView: View {
    var entry: MoonEntry

    private var night: Bool { entry.pose == .sleep }

    var body: some View {
        // Capybara sits up beside the score; the line gets the full width below it, so the two
        // never overlap (checked at the 148, 158 and 170 pt small-widget sizes).
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 2) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(entry.snapshot?.score.map(String.init) ?? "–")
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(red: 0.97, green: 0.86, blue: 0.58))
                            .lineLimit(1)
                        Image(systemName: "moon.fill").font(.system(size: 11))
                            .foregroundStyle(Color(red: 0.95, green: 0.79, blue: 0.42))
                    }
                    Text(LS("Moonlight charge"))
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                Image(entry.pose == .sleep ? "PoseTuck" : entry.pose.imageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 52, height: 52)
                    .offset(x: 4, y: -4)
                    .opacity(0.95)
                    .accessibilityHidden(true)
            }
            Text(entry.snapshot?.line ?? LS("Open OiOi Sleep Magic to see today's line."))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(4)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
        }
        .containerBackground(for: .widget) { Self.background(night: night) }
    }

    static func background(night: Bool) -> LinearGradient {
        LinearGradient(colors: night
                       ? [Color(red: 0.05, green: 0.08, blue: 0.19), Color(red: 0.12, green: 0.17, blue: 0.35)]
                       : [Color(red: 0.09, green: 0.13, blue: 0.24), Color(red: 0.36, green: 0.42, blue: 0.62)],
                       startPoint: .top, endPoint: .bottom)
    }
}

