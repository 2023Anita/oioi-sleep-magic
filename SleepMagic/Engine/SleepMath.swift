import Foundation

/// One night, assigned to the local day the user woke up on.
struct NightSummary: Equatable {
    var wakeDay: Date
    var segments: [SleepSegment]
    var asleepMinutes: Double
    var coreMinutes: Double
    var deepMinutes: Double
    var remMinutes: Double
    /// True when the source recorded stages (core / deep / REM).
    var hasStages: Bool
    /// Time in bed (minutes): union of in-bed and asleep intervals; nil without in-bed data.
    var inBedMinutes: Double?
    /// Awakenings longer than the threshold between falling asleep and the final wake-up; nil if unknown.
    var awakenings: Int?
    var sleepStart: Date?
    var sleepEnd: Date?

    var efficiency: Double? {
        guard let tib = inBedMinutes, tib > 0 else { return nil }
        return min(1, asleepMinutes / tib)
    }
    var awakeInBedMinutes: Double? {
        guard let tib = inBedMinutes else { return nil }
        return max(0, tib - asleepMinutes)
    }
    var remShare: Double? {
        guard hasStages, asleepMinutes > 0 else { return nil }
        return remMinutes / asleepMinutes
    }
    var midSleep: Date? {
        guard let s = sleepStart, let e = sleepEnd else { return nil }
        return s.addingTimeInterval(e.timeIntervalSince(s) / 2)
    }
}

enum SleepMath {
    /// Night window for a wake day: previous day 18:00 → wake day 18:00 (local).
    static func window(forWakeDay day: Date, calendar: Calendar) -> DateInterval {
        let start = calendar.date(byAdding: .hour, value: -6, to: day) ?? day
        let end = calendar.date(byAdding: .hour, value: 18, to: day) ?? day
        return DateInterval(start: start, end: end)
    }

    /// Merges overlapping intervals; returns them sorted.
    static func union(_ intervals: [DateInterval]) -> [DateInterval] {
        let sorted = intervals.filter { $0.duration > 0 }.sorted { $0.start < $1.start }
        var out: [DateInterval] = []
        for iv in sorted {
            if let last = out.last, iv.start <= last.end {
                out[out.count - 1] = DateInterval(start: last.start, end: max(last.end, iv.end))
            } else {
                out.append(iv)
            }
        }
        return out
    }

    static func minutes(_ intervals: [DateInterval]) -> Double {
        intervals.reduce(0) { $0 + $1.duration } / 60
    }

    static func night(wakeDay: Date, segments all: [SleepSegment], minAwakeSeconds: Double,
                      calendar: Calendar) -> NightSummary? {
        let w = window(forWakeDay: wakeDay, calendar: calendar)
        let segs = all.filter { $0.start >= w.start && $0.start < w.end && $0.duration > 0 }
            .sorted { $0.start < $1.start }
        let asleepSegs = segs.filter { $0.stage.isAsleep }
        guard !asleepSegs.isEmpty else { return nil }

        let asleepUnion = union(asleepSegs.map { DateInterval(start: $0.start, end: $0.end) })
        let asleep = minutes(asleepUnion)
        func sum(_ st: SleepStage) -> Double {
            segs.filter { $0.stage == st }.reduce(0) { $0 + $1.duration } / 60
        }
        let core = sum(.core), deep = sum(.deep), rem = sum(.rem)
        let hasStages = (core + deep + rem) > 0

        let inBedSegs = segs.filter { $0.stage == .inBed }
        var tib: Double?
        if !inBedSegs.isEmpty {
            let u = union((inBedSegs + asleepSegs).map { DateInterval(start: $0.start, end: $0.end) })
            tib = minutes(u)
        }

        let sleepStart = asleepUnion.first?.start
        let sleepEnd = asleepUnion.last?.end

        // Awakenings: awake periods (merged when back-to-back) inside the sleep period.
        var awakenings: Int?
        let awakeSegs = segs.filter { $0.stage == .awake }
        if hasStages || !awakeSegs.isEmpty {
            var awakeIntervals = awakeSegs.map { DateInterval(start: $0.start, end: $0.end) }
            // Gaps between asleep blocks with no record also count as awake time for stage sources.
            if hasStages {
                for (a, b) in zip(asleepUnion, asleepUnion.dropFirst()) where b.start > a.end {
                    awakeIntervals.append(DateInterval(start: a.end, end: b.start))
                }
            }
            let merged = mergeTouching(awakeIntervals, tolerance: 60)
            if let s = sleepStart, let e = sleepEnd {
                awakenings = merged.filter { $0.start >= s && $0.end <= e && $0.duration > minAwakeSeconds }.count
            } else {
                awakenings = 0
            }
        }

        return NightSummary(wakeDay: wakeDay, segments: segs, asleepMinutes: asleep, coreMinutes: core,
                            deepMinutes: deep, remMinutes: rem, hasStages: hasStages, inBedMinutes: tib,
                            awakenings: awakenings, sleepStart: sleepStart, sleepEnd: sleepEnd)
    }

    /// Merges intervals that overlap or are separated by at most `tolerance` seconds.
    static func mergeTouching(_ intervals: [DateInterval], tolerance: TimeInterval) -> [DateInterval] {
        let sorted = intervals.filter { $0.duration > 0 }.sorted { $0.start < $1.start }
        var out: [DateInterval] = []
        for iv in sorted {
            if let last = out.last, iv.start.timeIntervalSince(last.end) <= tolerance {
                out[out.count - 1] = DateInterval(start: last.start, end: max(last.end, iv.end))
            } else {
                out.append(iv)
            }
        }
        return out
    }

    // MARK: Sleep Regularity Index (Phillips et al. 2017)

    /// SRI = −100 + 200 × P(same sleep/wake state at the same clock minute on consecutive days).
    /// Uses 1-minute epochs from local midnight. A day counts only if it has at least
    /// `minAsleepMinutes` asleep (so days the watch was off are not read as "awake all day");
    /// a pair of consecutive days is used only when both count. Returns nil with fewer than
    /// `minValidDays` valid days or no valid pair.
    static func sri(segments: [SleepSegment], days: [Date], minAsleepMinutes: Double,
                    minValidDays: Int, calendar: Calendar) -> (value: Double, validDays: Int)? {
        guard days.count >= 2 else { return nil }
        let asleep = union(segments.filter { $0.stage.isAsleep }.map { DateInterval(start: $0.start, end: $0.end) })
        var grids: [[Bool]?] = []
        var valid = 0
        for day in days {
            var g = [Bool](repeating: false, count: 1440)
            let dayEnd = day.addingTimeInterval(1440 * 60)
            var count = 0
            for iv in asleep where iv.end > day && iv.start < dayEnd {
                let s = max(0, Int((iv.start.timeIntervalSince(day) / 60).rounded(.down)))
                let e = min(1440, Int((iv.end.timeIntervalSince(day) / 60).rounded(.up)))
                if e > s {
                    for m in s..<e {
                        // The epoch is asleep when its midpoint lies inside the interval.
                        let mid = day.addingTimeInterval(Double(m) * 60 + 30)
                        if mid >= iv.start && mid < iv.end && !g[m] { g[m] = true; count += 1 }
                    }
                }
            }
            if Double(count) >= minAsleepMinutes {
                grids.append(g); valid += 1
            } else {
                grids.append(nil)
            }
        }
        guard valid >= minValidDays else { return nil }
        var same = 0, total = 0
        for i in 0..<(grids.count - 1) {
            guard let a = grids[i], let b = grids[i + 1] else { continue }
            for m in 0..<1440 {
                total += 1
                if a[m] == b[m] { same += 1 }
            }
        }
        guard total > 0 else { return nil }
        return (-100 + 200 * Double(same) / Double(total), valid)
    }

    // MARK: Social jetlag (Wittmann et al. 2006)

    /// Mid-sleep as minutes after the local midnight that starts the wake day
    /// (negative = before midnight).
    static func midSleepMinutes(_ night: NightSummary) -> Double? {
        guard let mid = night.midSleep else { return nil }
        return mid.timeIntervalSince(night.wakeDay) / 60
    }

    /// |MSF − MSW| in hours. Free days = nights that end on Saturday or Sunday.
    static func socialJetlag(nights: [NightSummary], minFree: Int, minWork: Int, calendar: Calendar)
        -> (hours: Double, free: Double, work: Double)? {
        var free: [Double] = [], work: [Double] = []
        for n in nights {
            guard let m = midSleepMinutes(n) else { continue }
            let wd = calendar.component(.weekday, from: n.wakeDay)
            if wd == 1 || wd == 7 { free.append(m) } else { work.append(m) }
        }
        guard free.count >= minFree, work.count >= minWork else { return nil }
        let msf = free.reduce(0, +) / Double(free.count)
        let msw = work.reduce(0, +) / Double(work.count)
        return (abs(msf - msw) / 60, msf, msw)
    }

    // MARK: Statistics

    static func mean(_ xs: [Double]) -> Double? {
        xs.isEmpty ? nil : xs.reduce(0, +) / Double(xs.count)
    }

    /// Sample standard deviation (n − 1).
    static func sd(_ xs: [Double]) -> Double? {
        guard xs.count >= 2, let m = mean(xs) else { return nil }
        let v = xs.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(xs.count - 1)
        return sqrt(v)
    }
}
