#if DEBUG
import Foundation

/// Debug-only sample data for simulator screenshots.
/// Launch with `-SMDemo 1 -SMScreen today|trends|weekly`.
enum DemoMode {
    static var isActive: Bool { UserDefaults.standard.bool(forKey: "SMDemo") }

    static var screen: String { UserDefaults.standard.string(forKey: "SMScreen") ?? "today" }

    static var initialTab: AppTab {
        switch screen {
        case "trends": return .trends
        case "weekly": return .weekly
        case "settings", "reminders": return .settings
        default: return .today
        }
    }

    /// -SMScroll bottom
    static var scrollToBottom: Bool { UserDefaults.standard.string(forKey: "SMScroll") == "bottom" }
    /// -SMEmpty 1: no HealthKit data at all (phone without Watch, permissions skipped).
    static var empty: Bool { UserDefaults.standard.bool(forKey: "SMEmpty") }
    /// -SMPage n (onboarding page)
    static var onboardingPage: Int { UserDefaults.standard.integer(forKey: "SMPage") }
    /// -SMAutoTap 1
    static var autoTap: Bool { UserDefaults.standard.bool(forKey: "SMAutoTap") }

    /// Monday 2026-11-30, 07:12 local time.
    static var clock: Date {
        var c = DateComponents()
        c.year = 2026; c.month = 11; c.day = 30; c.hour = 7; c.minute = 12
        return Calendar.current.date(from: c) ?? Date()
    }

    private struct RNG {
        var state: UInt64
        mutating func next() -> Double {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(state >> 11) / Double(1 << 53)
        }
        mutating func normal(_ mean: Double, _ sd: Double) -> Double {
            let u1 = max(1e-9, next()), u2 = next()
            return mean + sd * sqrt(-2 * log(u1)) * cos(2 * .pi * u2)
        }
    }

    /// Fixed nights for the last week (wake day offset → bedtime minutes after midnight
    /// (negative = before midnight), asleep minutes, deep, REM, awakenings).
    private static let lastWeek: [Int: (bed: Double, asleep: Double, deep: Double, rem: Double, wakes: Int)] = [
        0: (-22, 444, 72, 98, 2),
        -1: (10, 468, 70, 104, 1),
        -2: (90, 372, 52, 80, 3),
        -3: (-18, 426, 64, 92, 1),
        -4: (-28, 444, 66, 96, 1),
        -5: (-12, 420, 61, 90, 2),
        -6: (-24, 432, 63, 94, 1),
    ]

    static func snapshot() -> HealthSnapshot {
        if empty { return HealthSnapshot() }
        let cal = Calendar.current
        let today = cal.startOfDay(for: clock)
        var rng = RNG(state: 20_261_130)
        var snap = HealthSnapshot()
        snap.age = 36

        for offset in -41...0 {
            guard let day = cal.date(byAdding: .day, value: offset, to: today) else { continue }
            let night: (bed: Double, asleep: Double, deep: Double, rem: Double, wakes: Int)
            if let fixed = lastWeek[offset] {
                night = fixed
            } else {
                let wd = cal.component(.weekday, from: day)
                let weekend = wd == 1 || wd == 7
                let asleep = rng.normal(weekend ? 450 : 420, 22)
                night = (rng.normal(weekend ? 40 : -20, 20), asleep, rng.normal(63, 7), asleep * rng.normal(0.22, 0.015),
                         Int(rng.next() * 3))
            }
            snap.segments += segments(wakeDay: day, bed: night.bed, asleep: night.asleep, deep: night.deep,
                                      rem: night.rem, wakes: night.wakes, calendar: cal)

            let fixedSteps: [Int: Double] = [-1: 8420, 0: 1240]
            snap.steps[day] = fixedSteps[offset] ?? rng.normal(8200, 1600)
            let fixedEx: [Int: Double] = [0: 6, -1: 42, -2: 18, -3: 35, -4: 24, -5: 31, -6: 30]
            snap.exerciseMinutes[day] = fixedEx[offset] ?? max(0, rng.normal(24, 10))
            let fixedSun: [Int: Double] = [-1: 46, 0: 4]
            snap.daylightMinutes[day] = fixedSun[offset] ?? max(5, rng.normal(offset > -8 ? 38 : 33, 8))
            snap.restingHR[day] = rng.normal(61, 1.6)
            snap.hrv[day] = rng.normal(46, 5)
            snap.respiratoryRate[day] = rng.normal(14.6, 0.35)
            snap.wristTemperature[day] = rng.normal(35.9, 0.12)
            snap.oxygenSaturation[day] = rng.normal(97, 0.6)
        }
        return snap
    }

    /// Builds a plausible staged night: cycles of core → deep → core → REM with short awakenings.
    private static func segments(wakeDay: Date, bed: Double, asleep: Double, deep: Double, rem: Double, wakes: Int,
                                 calendar: Calendar) -> [SleepSegment] {
        let start = wakeDay.addingTimeInterval(bed * 60)
        var out: [SleepSegment] = []
        let awakeEach = 6.0
        let inBedStart = start.addingTimeInterval(-9 * 60)
        let cycles = 5
        let deepPer = [0.34, 0.28, 0.2, 0.12, 0.06].map { $0 * deep }
        let remPer = [0.12, 0.17, 0.21, 0.24, 0.26].map { $0 * rem }
        let core = max(0, asleep - deep - rem)
        let corePer = core / Double(cycles * 2)
        var t = start
        func add(_ minutes: Double, _ stage: SleepStage) {
            guard minutes > 0.5 else { return }
            let e = t.addingTimeInterval(minutes * 60)
            out.append(SleepSegment(start: t, end: e, stage: stage))
            t = e
        }
        var wakesLeft = wakes
        for c in 0..<cycles {
            add(corePer, .core)
            add(deepPer[c], .deep)
            add(corePer, .core)
            add(remPer[c], .rem)
            if wakesLeft > 0 && c >= 1 && c < cycles - 1 {
                add(awakeEach, .awake)
                wakesLeft -= 1
            }
        }
        let end = t
        out.append(SleepSegment(start: inBedStart, end: end.addingTimeInterval(6 * 60), stage: .inBed))
        return out
    }
}
#endif
