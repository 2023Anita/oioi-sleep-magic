import Foundation

/// The parts of the moonlight-charge score, each 0–100, with its weight.
struct ScoreResult: Equatable {
    struct Part: Equatable {
        var label: FactLabel
        var value: Double
        var weight: Double
    }
    var value: Int
    var parts: [Part]
}

struct DailyReport {
    var day: Date
    var night: NightSummary?
    var score: ScoreResult?
    var sleepDuration: RuleResult?
    var efficiency: RuleResult?
    var awakenings: RuleResult?
    var rem: RuleResult?
    var deep: RuleResult?
    var exercise: RuleResult?
    var steps: RuleResult?
    var daylight: RuleResult?
    var body: RuleResult?
    var restingHR: RuleResult?

    // Plain values for the metric cards.
    var stepsYesterday: Double?
    var daylightMinutes: Double?
    var daylightDay: Date?
    var exerciseWeekMinutes: Double?
    var restingHRRecent: Double?
    var hrvRecent: Double?
    var respiratoryRecent: Double?
    var wristTempDelta: Double?
    var oxygenRecent: Double?

    /// Every rule that produced a line, in the order the Today screen lists them.
    var allResults: [RuleResult] {
        [sleepDuration, efficiency, awakenings, rem, deep, exercise, steps, daylight, body, restingHR].compactMap { $0 }
    }
}

struct WeeklyReport {
    var days: [Date]                       // the 7 wake days, oldest first
    var nights: [Date: NightSummary]
    var averageAsleepMinutes: Double?
    var sri: RuleResult?
    var sriValue: Double?
    var sriPrevious: Double?
    var jetlag: RuleResult?
    var jetlagHours: Double?
    var exerciseMinutes: Double?
    var daylightAverage: Double?
    var daylightPreviousAverage: Double?
}

struct RulesEngine {
    let config: RulesConfig
    var calendar: Calendar

    init(config: RulesConfig, calendar: Calendar = .current) {
        self.config = config
        self.calendar = calendar
    }

    func day(_ d: Date, plus n: Int) -> Date {
        calendar.date(byAdding: .day, value: n, to: calendar.startOfDay(for: d)) ?? d
    }

    // MARK: Age

    func effectiveAge(_ age: Int?) -> (age: Int, assumed: Bool) {
        if let a = age { return (a, false) }
        return (config.sleepDuration.defaultAge, true)
    }

    func durationBand(age: Int) -> RulesConfig.Band {
        let bands = config.sleepDuration.bands
        if let b = bands.first(where: { age >= $0.minAge && age <= $0.maxAge }) { return b }
        // Younger than the youngest band: use the youngest band.
        return age < (bands.map(\.minAge).min() ?? 0) ? bands.min(by: { $0.minAge < $1.minAge })! : bands.max(by: { $0.minAge < $1.minAge })!
    }

    // MARK: Nights

    func night(wakeDay: Date, snapshot: HealthSnapshot) -> NightSummary? {
        SleepMath.night(wakeDay: calendar.startOfDay(for: wakeDay), segments: snapshot.segments,
                        minAwakeSeconds: config.awakenings.minAwakeSeconds, calendar: calendar)
    }

    // MARK: S1 · sleep duration

    /// Minutes are rounded to whole minutes before comparing with the age band.
    func sleepDuration(minutes raw: Double, age: Int?) -> RuleResult {
        let m = raw.rounded()
        let (a, assumed) = effectiveAge(age)
        let band = durationBand(age: a)
        let facts: [Fact] = [
            Fact(label: .lastNightSleep, value: .duration(m)),
            Fact(label: .recommendedRange, value: .durationRange(band.minMinutes, band.maxMinutes)),
            Fact(label: assumed ? .ageAssumed : .ageUsed, value: .years(a)),
        ]
        if m < band.minMinutes {
            return RuleResult(state: "S1.short", pool: [0, 1, 2, 3],
                              values: ["duration": .duration(m), "gap": .duration(band.minMinutes - m)], facts: facts)
        }
        if m > band.maxMinutes {
            return RuleResult(state: "S1.long", pool: [0, 1, 2, 3], values: ["duration": .duration(m)], facts: facts)
        }
        return RuleResult(state: "S1.ok", pool: [0, 1, 2, 3], values: ["duration": .duration(m)], facts: facts)
    }

    // MARK: S2 · sleep efficiency

    /// Efficiency is rounded to a whole percent before it is compared (85 good, 75–84 fair, ≤74 low).
    func efficiency(_ night: NightSummary) -> RuleResult? {
        guard let eff = night.efficiency, let tib = night.inBedMinutes else { return nil }
        let pct = (eff * 100).rounded()
        let facts = [
            Fact(label: .timeInBed, value: .duration(tib)),
            Fact(label: .asleep, value: .duration(night.asleepMinutes)),
            Fact(label: .efficiency, value: .percent(pct)),
        ]
        let values: [String: CopyValue] = ["efficiency": .percent(pct), "awake_time": .duration(night.awakeInBedMinutes ?? 0)]
        let c = config.efficiency
        if pct >= Double(c.goodMinPercent) { return RuleResult(state: "S2.good", pool: [0, 1, 2, 3], values: values, facts: facts) }
        if pct <= Double(c.lowMaxPercent) { return RuleResult(state: "S2.low", pool: [0, 1, 2, 3], values: values, facts: facts) }
        return RuleResult(state: "S2.fair", pool: [0, 1, 2, 3], values: values, facts: facts)
    }

    // MARK: S3 · awakenings

    func awakenings(count: Int, age: Int?) -> RuleResult? {
        let c = config.awakenings
        let older = (age ?? 0) >= c.olderAge
        let goodMax = older ? c.goodMaxOlder : c.goodMax
        let facts = [
            Fact(label: .awakenings, value: .int(count)),
            Fact(label: .awakeningsGoodMax, value: .int(goodMax)),
            Fact(label: .awakeningsManyMin, value: .int(c.manyMin)),
        ]
        if count <= goodMax {
            // "Only {count} wake-up(s)" reads oddly with zero.
            return RuleResult(state: "S3.few", pool: count == 0 ? [0, 2, 3] : [0, 1, 2, 3],
                              values: ["count": .int(count)], facts: facts)
        }
        if count >= c.manyMin {
            return RuleResult(state: "S3.many", pool: [0, 1, 2, 3], values: ["count": .int(count)], facts: facts)
        }
        return nil
    }

    // MARK: S4 · REM

    /// Shown only when REM is 21–30 % of sleep (whole percent).
    func rem(_ night: NightSummary) -> RuleResult? {
        guard let share = night.remShare else { return nil }
        let pct = (share * 100).rounded()
        guard pct >= config.rem.minPercent, pct <= config.rem.maxPercent else { return nil }
        return RuleResult(state: "S4.rem", pool: [0, 1, 2, 3],
                          values: ["rem_time": .duration(night.remMinutes), "rem_pct": .percent(pct)],
                          facts: [Fact(label: .remTime, value: .duration(night.remMinutes)),
                                  Fact(label: .remShare, value: .percent(pct)),
                                  Fact(label: .remRange, value: .percentRange(config.rem.minPercent, config.rem.maxPercent))])
    }

    // MARK: S4 · deep sleep vs the user's own baseline

    func deep(tonight: Double, baseline: [Double]) -> RuleResult {
        let c = config.deep
        var facts = [Fact(label: .deepTime, value: .duration(tonight)),
                     Fact(label: .baselineNights, value: .int(baseline.count))]
        guard baseline.count >= c.minBaselineNights, let mean = SleepMath.mean(baseline) else {
            return RuleResult(state: "S4.deep", pool: [3], values: ["deep_time": .duration(tonight)], facts: facts)
        }
        facts.insert(Fact(label: .deepUsual, value: .duration(mean)), at: 1)
        let sd = SleepMath.sd(baseline) ?? 0
        let threshold = max(c.minDiffMinutes, c.minDiffSD * sd)
        let diff = tonight - mean
        let values: [String: CopyValue] = ["deep_time": .duration(tonight), "gap": .duration(abs(diff).rounded())]
        if diff >= threshold { return RuleResult(state: "S4.deep", pool: [0, 3], values: values, facts: facts) }
        if diff <= -threshold { return RuleResult(state: "S4.deep", pool: [2, 3], values: values, facts: facts) }
        return RuleResult(state: "S4.deep", pool: [1, 3], values: values, facts: facts)
    }

    // MARK: R1 · Sleep Regularity Index (weekly, personal comparison)

    func sriResult(current: Double, previous: Double?, validDays: Int) -> RuleResult {
        let shown = Int(min(100, max(0, current)).rounded())
        var facts = [Fact(label: .sriThisWeek, value: .int(shown)), Fact(label: .validDays, value: .int(validDays))]
        var values: [String: CopyValue] = ["sri": .int(shown)]
        guard let prev = previous else {
            return RuleResult(state: "R1.sri", pool: [1, 3], values: values, facts: facts)
        }
        let prevShown = Int(min(100, max(0, prev)).rounded())
        let change = shown - prevShown
        facts.insert(Fact(label: .sriLastWeek, value: .int(prevShown)), at: 1)
        values["change"] = .signedInt(change)
        if change >= config.sri.changeMin { return RuleResult(state: "R1.sri", pool: [0, 1, 3], values: values, facts: facts) }
        if change <= -config.sri.changeMin { return RuleResult(state: "R1.sri", pool: [2, 1], values: values, facts: facts) }
        return RuleResult(state: "R1.sri", pool: [1, 3], values: values, facts: facts)
    }

    // MARK: R2 · weekend jet lag (≥ 1 h is our own reminder line)

    func jetlagResult(hours: Double, free: Double, work: Double) -> RuleResult? {
        let rounded = (hours * 10).rounded() / 10
        guard rounded >= config.socialJetlag.minHours else { return nil }
        return RuleResult(state: "R2.jetlag", pool: [0, 1, 2, 3], values: ["hours": .hours(rounded)],
                          facts: [Fact(label: .freeMidsleep, value: .clock(free)),
                                  Fact(label: .workMidsleep, value: .clock(work)),
                                  Fact(label: .jetlag, value: .hours(rounded))])
    }

    // MARK: A1 · weekly exercise

    func exercise(weekMinutes m: Double) -> RuleResult {
        let c = config.exercise
        let mins = m.rounded()
        let facts = [Fact(label: .exerciseWeek, value: .minutesUnit(mins)),
                     Fact(label: .exerciseGoal, value: .measureRange(c.weeklyGoalMinutes, c.weeklyUpperMinutes, unit: .minutes))]
        if mins >= c.weeklyGoalMinutes {
            return RuleResult(state: "A1.met", pool: [0, 1, 2, 3], values: ["minutes": .int(Int(mins))], facts: facts)
        }
        return RuleResult(state: "A1.below", pool: [0, 1, 2, 3],
                          values: ["minutes": .int(Int(mins)), "gap": .minutesUnit(c.weeklyGoalMinutes - mins)], facts: facts)
    }

    // MARK: A2 · steps

    func steps(_ s: Double, age: Int?) -> RuleResult {
        let c = config.steps
        let older = (age ?? 0) >= c.olderAge
        let plateau = older ? c.plateauOlder : c.plateauYounger
        let n = Int(s.rounded())
        var facts = [Fact(label: .stepsYesterday, value: .grouped(n)),
                     Fact(label: .stepsPlateau, value: .groupedRange(plateau[0], plateau[1]))]
        if age == nil { facts.append(Fact(label: .ageAssumed, value: .years(config.sleepDuration.defaultAge))) }
        // Line 4 needs walking distance, which v1 does not read, so it is never used.
        if n >= plateau[0] {
            return RuleResult(state: "A2.steps", pool: [0, 2], values: ["steps": .grouped(n)], facts: facts)
        }
        return RuleResult(state: "A2.steps", pool: [1, 2], values: ["steps": .grouped(n), "gap": .grouped(plateau[0] - n)], facts: facts)
    }

    // MARK: A3 · daylight vs the user's own usual

    func daylight(minutes v: Double, baseline: [Double]) -> RuleResult {
        let c = config.daylight
        let mins = v.rounded()
        var facts = [Fact(label: .daylightDay, value: .minutesUnit(mins))]
        let values: [String: CopyValue] = ["minutes": .int(Int(mins))]
        guard baseline.count >= c.minBaselineDays, let mean = SleepMath.mean(baseline) else {
            return RuleResult(state: "A3.daylight", pool: [3], values: values, facts: facts)
        }
        facts.append(Fact(label: .daylightUsual, value: .minutesUnit(mean.rounded())))
        if v >= mean * c.moreRatio && v - mean >= c.minDiffMinutes {
            return RuleResult(state: "A3.daylight", pool: [0, 3], values: values, facts: facts)
        }
        if v <= mean * c.lessRatio && mean - v >= c.minDiffMinutes {
            return RuleResult(state: "A3.daylight", pool: [1, 3], values: values, facts: facts)
        }
        // Line 3 (a personal pattern) needs a correlation the app does not compute in v1.
        return RuleResult(state: "A3.daylight", pool: [3], values: values, facts: facts)
    }

    // MARK: B1 · body signals vs the user's own baseline (|z| ≥ 2 is our own rule)

    struct MetricComparison: Equatable {
        var metric: BodyMetric
        var recent: Double
        var baseline: Double
        var z: Double
    }

    func compare(_ metric: BodyMetric, values: [Date: Double], today: Date) -> MetricComparison? {
        let c = config.body
        let t = calendar.startOfDay(for: today)
        let recentDays = (0..<c.recentDays).map { day(t, plus: -$0) }
        let baseDays = (c.recentDays..<(c.recentDays + c.baselineDays)).map { day(t, plus: -$0) }
        let recent = recentDays.compactMap { values[$0] }
        let base = baseDays.compactMap { values[$0] }
        guard recent.count >= c.minRecentDays, base.count >= c.minBaselineDays,
              let rm = SleepMath.mean(recent), let bm = SleepMath.mean(base), let sd = SleepMath.sd(base), sd > 0 else { return nil }
        return MetricComparison(metric: metric, recent: rm, baseline: bm, z: (rm - bm) / sd)
    }

    func body(comparisons: [MetricComparison]) -> RuleResult? {
        guard !comparisons.isEmpty else { return nil }
        var facts: [Fact] = []
        for c in comparisons {
            facts.append(Fact(label: .metricRecent, value: measure(c.metric, c.recent), metric: c.metric))
            facts.append(Fact(label: .metricBaseline, value: measure(c.metric, c.baseline), metric: c.metric))
            facts.append(Fact(label: .metricZ, value: .measure((c.z * 10).rounded() / 10, decimals: 1, unit: .zScore), metric: c.metric))
        }
        let different = comparisons.filter { abs($0.z) >= config.body.zThreshold }.map(\.metric)
        if !different.isEmpty {
            return RuleResult(state: "B1.different", pool: [0, 1, 2, 3], values: ["metric": .metrics(different)], facts: facts)
        }
        let all3: Set<BodyMetric> = [.restingHeartRate, .respiratoryRate, .wristTemperature]
        let covered = Set(comparisons.map(\.metric))
        // Line 1 names heart rate, breathing and wrist temperature: only when all three were compared.
        return RuleResult(state: "B1.same", pool: all3.isSubset(of: covered) ? [0, 1, 2, 3] : [1, 2, 3], facts: facts)
    }

    func measure(_ m: BodyMetric, _ v: Double) -> CopyValue {
        switch m {
        case .restingHeartRate: return .measure(v, decimals: 0, unit: .bpm)
        case .hrv: return .measure(v, decimals: 0, unit: .ms)
        case .respiratoryRate: return .measure(v, decimals: 1, unit: .breathsPerMinute)
        case .wristTemperature: return .measure(v, decimals: 2, unit: .celsius)
        }
    }

    // MARK: H1 · resting heart rate (most adults 60–100 bpm)

    func restingHR(recent: Double, usual: Double?) -> RuleResult {
        let c = config.restingHR
        let v = recent.rounded()
        var facts = [Fact(label: .restingHR7d, value: .measure(v, decimals: 0, unit: .bpm)),
                     Fact(label: .restingHRRange, value: .measureRange(c.minBpm, c.maxBpm, unit: .bpm))]
        if let u = usual { facts.insert(Fact(label: .restingHRUsual, value: .measure(u.rounded(), decimals: 0, unit: .bpm)), at: 1) }
        let values: [String: CopyValue] = ["value": .int(Int(v))]
        if v > c.maxBpm { return RuleResult(state: "H1.rhr", pool: [2], values: values, facts: facts) }
        if v < c.minBpm { return RuleResult(state: "H1.rhr", pool: [3], values: values, facts: facts) }
        if let u = usual, u - v >= c.lowerThanUsualBpm {
            return RuleResult(state: "H1.rhr", pool: [1, 0], values: values, facts: facts)
        }
        return RuleResult(state: "H1.rhr", pool: [0], values: values, facts: facts)
    }

    // MARK: Score ("moonlight charge")

    /// Weighted mean of the parts that have data (duration 50, efficiency 25, awakenings 15, REM 10).
    /// Duration: 100 inside the age range, minus 40 per hour outside it. Efficiency: 100 at ≥85 %,
    /// linear down to 0 at 50 %. Awakenings: 100 when few, 70 in between, 40 when many.
    /// REM: 100 inside 21–30 %, else 70. Not a medical score.
    func score(night: NightSummary, age: Int?) -> ScoreResult {
        let s = config.score
        var parts: [ScoreResult.Part] = []
        let band = durationBand(age: effectiveAge(age).age)
        let m = night.asleepMinutes
        var outsideHours = 0.0
        if m < band.minMinutes { outsideHours = (band.minMinutes - m) / 60 }
        if m > band.maxMinutes { outsideHours = (m - band.maxMinutes) / 60 }
        parts.append(.init(label: .scoreDuration, value: max(0, 100 - s.durationPenaltyPerHourOutside * outsideHours), weight: s.weights.duration))
        if let eff = night.efficiency {
            let pct = (eff * 100).rounded()
            let good = Double(config.efficiency.goodMinPercent)
            let v = pct >= good ? 100 : max(0, min(100, (pct - s.efficiencyFloorPercent) / (good - s.efficiencyFloorPercent) * 100))
            parts.append(.init(label: .scoreEfficiency, value: v, weight: s.weights.efficiency))
        }
        if let count = night.awakenings {
            let c = config.awakenings
            let goodMax = (age ?? 0) >= c.olderAge ? c.goodMaxOlder : c.goodMax
            let v: Double = count <= goodMax ? 100 : (count >= c.manyMin ? s.awakeningsMany : s.awakeningsBetween)
            parts.append(.init(label: .scoreAwakenings, value: v, weight: s.weights.awakenings))
        }
        if let share = night.remShare {
            let pct = (share * 100).rounded()
            let v = (pct >= config.rem.minPercent && pct <= config.rem.maxPercent) ? 100 : s.remOutside
            parts.append(.init(label: .scoreREM, value: v, weight: s.weights.rem))
        }
        let totalW = parts.reduce(0) { $0 + $1.weight }
        let value = totalW > 0 ? parts.reduce(0) { $0 + $1.value * $1.weight } / totalW : 0
        return ScoreResult(value: Int(value.rounded()), parts: parts)
    }

    // MARK: Reports

    func daily(snapshot: HealthSnapshot, now: Date) -> DailyReport {
        let today = calendar.startOfDay(for: now)
        var r = DailyReport(day: today)
        let age = snapshot.age

        if let n = night(wakeDay: today, snapshot: snapshot) {
            r.night = n
            r.score = score(night: n, age: age)
            r.sleepDuration = sleepDuration(minutes: n.asleepMinutes, age: age)
            r.efficiency = efficiency(n)
            if let count = n.awakenings { r.awakenings = awakenings(count: count, age: age) }
            r.rem = rem(n)
            if n.hasStages {
                let base = (1...config.deep.baselineNights).compactMap { i -> Double? in
                    guard let b = night(wakeDay: day(today, plus: -i), snapshot: snapshot), b.hasStages else { return nil }
                    return b.deepMinutes
                }
                r.deep = deep(tonight: n.deepMinutes, baseline: base)
            }
        }

        // A1: the 7 days ending today.
        let week = (0..<7).map { day(today, plus: -$0) }
        let ex = week.compactMap { snapshot.exerciseMinutes[$0] }
        if !ex.isEmpty {
            let total = ex.reduce(0, +)
            r.exerciseWeekMinutes = total
            r.exercise = exercise(weekMinutes: total)
        }

        // A2: yesterday's steps.
        if let s = snapshot.steps[day(today, plus: -1)] {
            r.stepsYesterday = s
            r.steps = steps(s, age: age)
        }

        // A3: today's daylight after 17:00, otherwise yesterday's (a full day).
        let hour = calendar.component(.hour, from: now)
        let dDay = hour >= 17 ? today : day(today, plus: -1)
        if let v = snapshot.daylightMinutes[dDay] {
            r.daylightMinutes = v
            r.daylightDay = dDay
            let base = (1...config.daylight.baselineDays).compactMap { snapshot.daylightMinutes[day(dDay, plus: -$0)] }
            r.daylight = daylight(minutes: v, baseline: base)
        }

        // B1 + H1.
        var comps: [MetricComparison] = []
        for m in BodyMetric.allCases {
            if let c = compare(m, values: snapshot.values(for: m), today: today) { comps.append(c) }
        }
        r.body = body(comparisons: comps)

        let recentRHR = week.compactMap { snapshot.restingHR[$0] }
        if let rm = SleepMath.mean(recentRHR) {
            r.restingHRRecent = rm
            let usual = comps.first(where: { $0.metric == .restingHeartRate })?.baseline
            r.restingHR = restingHR(recent: rm, usual: usual)
        }
        r.hrvRecent = SleepMath.mean(week.compactMap { snapshot.hrv[$0] })
        r.respiratoryRecent = SleepMath.mean(week.compactMap { snapshot.respiratoryRate[$0] })
        if let lastTemp = week.lazy.compactMap({ snapshot.wristTemperature[$0] }).first {
            let base = (7..<35).compactMap { snapshot.wristTemperature[day(today, plus: -$0)] }
            if let bm = SleepMath.mean(base), base.count >= 7 { r.wristTempDelta = lastTemp - bm }
        }
        r.oxygenRecent = week.lazy.compactMap({ snapshot.oxygenSaturation[$0] }).first
        return r
    }

    func weekly(snapshot: HealthSnapshot, now: Date) -> WeeklyReport {
        let today = calendar.startOfDay(for: now)
        let days = (0..<7).reversed().map { day(today, plus: -$0) }
        var nights: [Date: NightSummary] = [:]
        for d in days { if let n = night(wakeDay: d, snapshot: snapshot) { nights[d] = n } }
        var w = WeeklyReport(days: days, nights: nights)
        let asleep = nights.values.map(\.asleepMinutes)
        w.averageAsleepMinutes = SleepMath.mean(asleep)

        let c = config.sri
        let thisDays = (1...c.days).reversed().map { day(today, plus: -$0) }
        let prevDays = ((c.days + 1)...(2 * c.days)).reversed().map { day(today, plus: -$0) }
        if let cur = SleepMath.sri(segments: snapshot.segments, days: thisDays, minAsleepMinutes: c.minAsleepMinutesPerDay,
                                   minValidDays: c.minValidDays, calendar: calendar) {
            let prev = SleepMath.sri(segments: snapshot.segments, days: prevDays, minAsleepMinutes: c.minAsleepMinutesPerDay,
                                     minValidDays: c.minValidDays, calendar: calendar)
            w.sriValue = cur.value
            w.sriPrevious = prev?.value
            w.sri = sriResult(current: cur.value, previous: prev?.value, validDays: cur.validDays)
        }

        let sj = config.socialJetlag
        if let j = SleepMath.socialJetlag(nights: days.compactMap { nights[$0] }, minFree: sj.minFreeNights,
                                          minWork: sj.minWorkNights, calendar: calendar) {
            w.jetlagHours = j.hours
            w.jetlag = jetlagResult(hours: j.hours, free: j.free, work: j.work)
        }

        let ex = days.compactMap { snapshot.exerciseMinutes[$0] }
        if !ex.isEmpty { w.exerciseMinutes = ex.reduce(0, +) }
        let dl = (1...7).compactMap { snapshot.daylightMinutes[day(today, plus: -$0)] }
        let dlPrev = (8...14).compactMap { snapshot.daylightMinutes[day(today, plus: -$0)] }
        w.daylightAverage = SleepMath.mean(dl)
        w.daylightPreviousAverage = SleepMath.mean(dlPrev)
        return w
    }
}
