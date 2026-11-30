import SwiftUI
import SwiftData
import Charts

private struct Pt: Identifiable {
    var day: Date
    var a: Double
    var b: Double = 0
    var id: Date { day }
}

struct TrendsView: View {
    @EnvironmentObject private var model: AppModel
    @Query(sort: \DayRecord.day) private var records: [DayRecord]
    @State private var range = 7

    private var shown: [DayRecord] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: model.now)
        guard let start = cal.date(byAdding: .day, value: -(range - 1), to: today) else { return records }
        return records.filter { $0.day >= start && $0.day <= today }
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 14) {
                    Picker(LS("Range"), selection: $range) {
                        Text(LS("7 days")).tag(7)
                        Text(LS("28 days")).tag(28)
                    }
                    .pickerStyle(.segmented)
                    .padding(.bottom, 4)

                    let data = shown
                    if data.isEmpty {
                        emptyState
                    } else {
                        sleepChart(data)
                        scoreChart(data)
                        stagesChart(data)
                        stepsChart(data)
                        daylightChart(data)
                        heartChart(data)
                    }
                    NoticeFooter(notices: model.notices).padding(.bottom, 24).id("bottom")
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 20) }
            .task {
                guard Demo.scrollToBottom else { return }
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                proxy.scrollTo("bottom", anchor: .bottom)
            }
            }
            .background(WashiBackground())
            .navigationTitle(LS("Trends"))
            .toolbarBackground(.hidden, for: .navigationBar)
        }
    }

    private func card<C: View>(_ title: String, _ subtitle: String? = nil, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).scaledFont(15, .bold)
                Spacer()
                if let subtitle { Text(subtitle).scaledFont(12).foregroundStyle(Theme.cream.opacity(0.65)) }
            }
            c()
                // Axis labels and legends stay readable without crowding at accessibility sizes.
                .dynamicTypeSize(...DynamicTypeSize.large)
                .frame(height: 180)
        }
        .foregroundStyle(Theme.cream)
        .glassCard(radius: 26, padding: 14)
    }

    @ViewBuilder
    private func sleepChart(_ data: [DayRecord]) -> some View {
        let pts: [Pt] = data.compactMap { r in r.asleepMinutes.map { Pt(day: r.day, a: $0 / 60) } }
        if !pts.isEmpty {
            let e = model.engine
            let band = e.durationBand(age: e.effectiveAge(model.snapshot.age).age)
            let avg = pts.map(\.a).reduce(0, +) / Double(pts.count)
            card(LS("Sleep"), LS("Average {duration}").filled(["duration": model.formatter.duration(avg * 60)])) {
                Chart {
                    RuleMark(y: .value("min", band.minMinutes / 60))
                        .foregroundStyle(Theme.gold.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    RuleMark(y: .value("max", band.maxMinutes / 60))
                        .foregroundStyle(Theme.gold.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    ForEach(pts) { p in
                        BarMark(x: .value("Day", p.day, unit: .day), y: .value("Hours", p.a))
                            .foregroundStyle(LinearGradient(colors: [Theme.goldPale, Theme.goldDeep], startPoint: .top, endPoint: .bottom))
                            .cornerRadius(4)
                    }
                }
                .chartYAxis { AxisMarks(position: .leading) { _ in AxisGridLine().foregroundStyle(Color.white.opacity(0.1)); AxisValueLabel().foregroundStyle(Theme.cream.opacity(0.6)) } }
                .chartXAxis { AxisMarks(values: .stride(by: .day, count: range > 7 ? 7 : 1)) { _ in AxisValueLabel(format: .dateTime.day()).foregroundStyle(Theme.cream.opacity(0.6)) } }
            }
        }
    }

    @ViewBuilder
    private func scoreChart(_ data: [DayRecord]) -> some View {
        let pts: [Pt] = data.compactMap { r in r.score.map { Pt(day: r.day, a: Double($0)) } }
        if pts.count >= 2 {
            card(LS("Moonlight charge")) {
                Chart {
                    ForEach(pts) { p in
                        LineMark(x: .value("Day", p.day, unit: .day), y: .value("Score", p.a))
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(Theme.gold)
                        PointMark(x: .value("Day", p.day, unit: .day), y: .value("Score", p.a))
                            .foregroundStyle(Theme.goldLight)
                            .symbolSize(20)
                    }
                }
                .chartYScale(domain: 0.0...100.0)
                .chartYAxis { AxisMarks(position: .leading) { _ in AxisGridLine().foregroundStyle(Color.white.opacity(0.1)); AxisValueLabel().foregroundStyle(Theme.cream.opacity(0.6)) } }
                .chartXAxis { AxisMarks(values: .stride(by: .day, count: range > 7 ? 7 : 1)) { _ in AxisValueLabel(format: .dateTime.day()).foregroundStyle(Theme.cream.opacity(0.6)) } }
            }
        }
    }

    @ViewBuilder
    private func stagesChart(_ data: [DayRecord]) -> some View {
        let pts: [Pt] = data.compactMap { r -> Pt? in
            guard let d = r.deepMinutes, let m = r.remMinutes else { return nil }
            return Pt(day: r.day, a: d / 60, b: m / 60)
        }
        if !pts.isEmpty {
            card(LS("Deep & REM"), LS("hours")) {
                Chart {
                    ForEach(pts) { p in
                        BarMark(x: .value("Day", p.day, unit: .day), y: .value("Hours", p.a))
                            .foregroundStyle(by: .value("Stage", LS("Deep")))
                        BarMark(x: .value("Day", p.day, unit: .day), y: .value("Hours", p.b))
                            .foregroundStyle(by: .value("Stage", "REM"))
                    }
                }
                .chartForegroundStyleScale([LS("Deep"): Theme.deep, "REM": Theme.rem])
                .chartLegend(position: .top, alignment: .leading, spacing: 16)
                .chartYScale(domain: 0...(Double(pts.map { $0.a + $0.b }.max() ?? 2) * 1.2))
                .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in AxisGridLine().foregroundStyle(Color.white.opacity(0.1)); AxisValueLabel().foregroundStyle(Theme.cream.opacity(0.6)) } }
                .chartXAxis { AxisMarks(values: .stride(by: .day, count: range > 7 ? 7 : 1)) { _ in AxisValueLabel(format: .dateTime.day()).foregroundStyle(Theme.cream.opacity(0.6)) } }
            }
        }
    }

    @ViewBuilder
    private func stepsChart(_ data: [DayRecord]) -> some View {
        let pts: [Pt] = data.compactMap { r in r.steps.map { Pt(day: r.day, a: $0) } }
        if !pts.isEmpty {
            let c = AppModel.config.steps
            let older = (model.snapshot.age ?? 0) >= c.olderAge
            let plateau = older ? c.plateauOlder : c.plateauYounger
            card(LS("Steps"), LS("Plateau {range}").filled(["range": model.formatter.format(.groupedRange(plateau[0], plateau[1]))])) {
                Chart {
                    RuleMark(y: .value("min", Double(plateau[0])))
                        .foregroundStyle(Theme.gold.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    ForEach(pts) { p in
                        BarMark(x: .value("Day", p.day, unit: .day), y: .value("Steps", p.a))
                            .foregroundStyle(Theme.core)
                            .cornerRadius(4)
                    }
                }
                .chartYAxis { AxisMarks(position: .leading) { _ in AxisGridLine().foregroundStyle(Color.white.opacity(0.1)); AxisValueLabel().foregroundStyle(Theme.cream.opacity(0.6)) } }
                .chartXAxis { AxisMarks(values: .stride(by: .day, count: range > 7 ? 7 : 1)) { _ in AxisValueLabel(format: .dateTime.day()).foregroundStyle(Theme.cream.opacity(0.6)) } }
            }
        }
    }

    @ViewBuilder
    private func daylightChart(_ data: [DayRecord]) -> some View {
        let pts: [Pt] = data.compactMap { r in r.daylightMinutes.map { Pt(day: r.day, a: $0) } }
        if !pts.isEmpty {
            card(LS("Daylight"), LS("minutes")) {
                Chart {
                    ForEach(pts) { p in
                        BarMark(x: .value("Day", p.day, unit: .day), y: .value("Minutes", p.a))
                            .foregroundStyle(Theme.goldPale.opacity(0.85))
                            .cornerRadius(4)
                    }
                }
                .chartYAxis { AxisMarks(position: .leading) { _ in AxisGridLine().foregroundStyle(Color.white.opacity(0.1)); AxisValueLabel().foregroundStyle(Theme.cream.opacity(0.6)) } }
                .chartXAxis { AxisMarks(values: .stride(by: .day, count: range > 7 ? 7 : 1)) { _ in AxisValueLabel(format: .dateTime.day()).foregroundStyle(Theme.cream.opacity(0.6)) } }
            }
        }
    }

    @ViewBuilder
    private func heartChart(_ data: [DayRecord]) -> some View {
        let pts: [Pt] = data.compactMap { r in r.restingHR.map { Pt(day: r.day, a: $0) } }
        if pts.count >= 2 {
            let lo = max(30, (pts.map(\.a).min() ?? 50) - 6)
            let hi = (pts.map(\.a).max() ?? 80) + 6
            card(LS("Resting heart rate"), "bpm") {
                Chart {
                    ForEach(pts) { p in
                        LineMark(x: .value("Day", p.day, unit: .day), y: .value("bpm", p.a))
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(Theme.seal)
                        PointMark(x: .value("Day", p.day, unit: .day), y: .value("bpm", p.a))
                            .foregroundStyle(Theme.seal)
                            .symbolSize(16)
                    }
                }
                .chartYScale(domain: lo...hi)
                .chartYAxis { AxisMarks(position: .leading) { _ in AxisGridLine().foregroundStyle(Color.white.opacity(0.1)); AxisValueLabel().foregroundStyle(Theme.cream.opacity(0.6)) } }
                .chartXAxis { AxisMarks(values: .stride(by: .day, count: range > 7 ? 7 : 1)) { _ in AxisValueLabel(format: .dateTime.day()).foregroundStyle(Theme.cream.opacity(0.6)) } }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            CapyView(pose: .read, height: 120, fx: .stars)
            Text(LS("Trends appear after a few nights of data.")).scaledFont(15, .semibold)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(Theme.cream)
        .frame(maxWidth: .infinity)
        .glassCard()
    }
}
