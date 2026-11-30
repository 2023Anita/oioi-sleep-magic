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
        ZStack(alignment: .topLeading) {
            Image(entry.pose == .sleep ? "PoseTuck" : entry.pose.imageName)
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
                    .minimumScaleFactor(0.85)
                    .padding(.trailing, 30)
                    .padding(.top, 4)
            }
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

