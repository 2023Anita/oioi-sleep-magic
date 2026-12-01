import Foundation
import SwiftData
import SwiftUI
import WidgetKit

/// Age band chosen in onboarding when Health has no date of birth (optional).
enum AgeBand: String, CaseIterable, Identifiable {
    case unset = ""
    case teen = "14-17"
    case adult = "18-59"
    case sixties = "60-64"
    case older = "65+"

    var id: String { rawValue }
    var representativeAge: Int? {
        switch self {
        case .unset: return nil
        case .teen: return 16
        case .adult: return 35
        case .sixties: return 62
        case .older: return 70
        }
    }
    var label: String {
        switch self {
        case .unset: return LS("Prefer not to say")
        case .teen: return "14–17"
        case .adult: return "18–59"
        case .sixties: return "60–64"
        case .older: return "65+"
        }
    }
}

enum AppTab: Hashable {
    case today, trends, weekly, settings
}

/// A rule result ready to show: today's line plus what the "Why" sheet needs.
struct Insight: Identifiable, Equatable {
    var id: String { result.state }
    var result: RuleResult
    var line: String
    var lineIndex: Int
}

@MainActor
final class AppModel: ObservableObject {
    static let config = RulesConfig.load(bundle: .main)
    static let copy = CopyBook.load(bundle: .main)

    @Published private(set) var snapshot = HealthSnapshot()
    @Published private(set) var daily: DailyReport?
    @Published private(set) var weekly: WeeklyReport?
    @Published private(set) var isLoading = false
    @Published private(set) var hasLoadedOnce = false
    @Published var refreshCount = 0

    var calendar: Calendar { .current }
    var now: Date { Demo.clock(Date()) }
    var lang: String { AppLocalization.resolvedCode }
    var engine: RulesEngine { RulesEngine(config: Self.config, calendar: calendar) }

    var ageBand: AgeBand {
        AgeBand(rawValue: UserDefaults.standard.string(forKey: "sm.ageBand") ?? "") ?? .unset
    }

    func refresh(context: ModelContext?) async {
        isLoading = true
        defer { isLoading = false; hasLoadedOnce = true; refreshCount += 1 }
        let snap: HealthSnapshot
        if let demo = Demo.snapshot() {
            snap = demo
        } else {
            snap = await HealthService.shared.snapshot(now: now, fallbackAge: ageBand.representativeAge)
        }
        snapshot = snap
        let e = engine
        let d = e.daily(snapshot: snap, now: now)
        daily = d
        weekly = e.weekly(snapshot: snap, now: now)
        if let context { cache(snap, report: d, context: context) }
        publishWidget(d)
        // Reminders: "Auto" bedtime follows the last 14 nights; reschedule on every open.
        let starts = (0..<ReminderSettings.autoNights).compactMap { i -> Date? in
            e.night(wakeDay: e.day(calendar.startOfDay(for: now), plus: -i), snapshot: snap)?.sleepStart
        }
        let reminders = ReminderCenter.shared
        reminders.updateAutoOnset(ReminderPlanner.averageOnset(starts, calendar: calendar))
        await reminders.reschedule()
        publishWatch(d)
    }

    // MARK: Lines

    func insight(_ r: RuleResult?) -> Insight? {
        guard let r, let picked = Self.copy.line(for: r, day: now, lang: lang, calendar: calendar) else { return nil }
        return Insight(result: r, line: picked.text, lineIndex: picked.index)
    }

    var notices: [String] { Self.copy.notices(lang: lang) }

    func stateTitle(_ state: String) -> String {
        Self.copy.state(state, lang: lang)?.title ?? state
    }

    func stateNote(_ state: String) -> String? {
        Self.copy.state(state, lang: lang)?.note
    }

    var formatter: CopyFormatter { CopyFormatter(lang: lang) }

    // MARK: Cache + widget

    private func cache(_ snap: HealthSnapshot, report: DailyReport, context: ModelContext) {
        let e = engine
        let today = calendar.startOfDay(for: now)
        let existing = (try? context.fetch(FetchDescriptor<DayRecord>())) ?? []
        var byDay = Dictionary(existing.map { ($0.day, $0) }, uniquingKeysWith: { a, _ in a })
        for i in 0..<35 {
            let day = e.day(today, plus: -i)
            let night = e.night(wakeDay: day, snapshot: snap)
            let hasAny = night != nil || snap.steps[day] != nil || snap.daylightMinutes[day] != nil
            guard hasAny else { continue }
            let rec: DayRecord
            if let found = byDay[day] {
                rec = found
            } else {
                rec = DayRecord(day: day)
                context.insert(rec)
                byDay[day] = rec
            }
            rec.asleepMinutes = night?.asleepMinutes
            rec.score = night.map { e.score(night: $0, age: snap.age).value }
            rec.deepMinutes = night.flatMap { $0.hasStages ? $0.deepMinutes : nil }
            rec.remMinutes = night.flatMap { $0.hasStages ? $0.remMinutes : nil }
            rec.steps = snap.steps[day]
            rec.exerciseMinutes = snap.exerciseMinutes[day]
            rec.daylightMinutes = snap.daylightMinutes[day]
            rec.restingHR = snap.restingHR[day]
            rec.updated = Date()
        }
        try? context.save()
    }

    private func publishWidget(_ d: DailyReport) {
        let line = insight(d.sleepDuration)?.line ?? LS("Open the app after a night with your Apple Watch to see your line.")
        SharedSnapshot.save(SharedSnapshot(score: d.score?.value, line: line, updated: Date()))
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Sends last night's result to the Apple Watch app (score, line, pose, the week's moons
    /// and the bedtime reminder). Nothing else leaves the phone, and nothing goes online.
    private func publishWatch(_ d: DailyReport) {
        let e = engine
        let goal = e.durationBand(age: e.effectiveAge(snapshot.age).age).minMinutes
        let moons: [Double] = (weekly?.days ?? []).map { day in
            guard let m = weekly?.nights[day]?.asleepMinutes else { return -1 }
            return MoonMath.litFraction(asleepMinutes: m, goalMinutes: goal)
        }
        let r = ReminderCenter.shared
        let payload = WatchPayload(score: d.score?.value,
                                   line: insight(d.sleepDuration)?.line ?? "",
                                   asleepMinutes: d.night?.asleepMinutes,
                                   pose: pose.rawValue,
                                   moons: moons,
                                   bedtimeTarget: r.settings.bedtimeOn ? r.targetBedtime : nil,
                                   bedtimeReminder: r.settings.bedtimeOn ? r.bedtimeFire : nil,
                                   lang: lang,
                                   updated: Date())
        WatchBridge.shared.publish(payload)
    }

    /// Settings → Delete data: the local cache, settings and the widget snapshot.
    /// (Apple Health data is not touched; the app cannot write or delete it.)
    func deleteAllData(context: ModelContext) {
        try? context.delete(model: DayRecord.self)
        try? context.save()
        SharedSnapshot.clear()
        WatchBridge.shared.clear()
        for key in ["sm.ageBand", "sm.onboarded", "sm.healthAsked"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
        ReminderCenter.shared.reset()
        snapshot = HealthSnapshot()
        daily = nil
        weekly = nil
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Capybara pose for the Today screen, from last night's result (copy-library notes:
    /// S1 enough = stretching, short = rubbing eyes, long = hugging the blanket).
    var pose: CapyPose {
        guard let d = daily, let s = d.sleepDuration else { return .idle }
        switch s.state {
        case "S1.ok": return d.awakenings?.state == "S3.many" ? .tired : .stretch
        case "S1.short":
            if let n = d.night, n.asleepMinutes < 360 { return .tired }
            return .wake
        case "S1.long": return .tuck
        default: return .idle
        }
    }

    /// Night-time look for empty states.
    var restingPose: CapyPose {
        CapyPose.forTime(now) == .sleep ? .tuck : .read
    }
}
