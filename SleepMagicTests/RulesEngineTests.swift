import XCTest

/// Boundary tests for every rule. The engine and its JSON are compiled into this bundle.
final class RulesEngineTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }()
    lazy var config = RulesConfig.load(bundle: Bundle(for: RulesEngineTests.self))
    lazy var engine = RulesEngine(config: config, calendar: cal)

    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    func night(asleep: Double, inBed: Double? = nil, rem: Double = 0, deep: Double = 0, core: Double = 0,
               awakenings: Int? = nil) -> NightSummary {
        NightSummary(wakeDay: date(2026, 11, 30), segments: [], asleepMinutes: asleep, coreMinutes: core,
                     deepMinutes: deep, remMinutes: rem, hasStages: (rem + deep + core) > 0, inBedMinutes: inBed,
                     awakenings: awakenings, sleepStart: nil, sleepEnd: nil)
    }

    // MARK: S1

    func testSleepDurationAdultBoundaries() {
        XCTAssertEqual(engine.sleepDuration(minutes: 419, age: 30).state, "S1.short")
        XCTAssertEqual(engine.sleepDuration(minutes: 420, age: 30).state, "S1.ok")
        XCTAssertEqual(engine.sleepDuration(minutes: 540, age: 30).state, "S1.ok")
        XCTAssertEqual(engine.sleepDuration(minutes: 541, age: 30).state, "S1.long")
        XCTAssertEqual(engine.sleepDuration(minutes: 419.6, age: 30).state, "S1.ok", "rounded to whole minutes")
        XCTAssertEqual(engine.sleepDuration(minutes: 420, age: 64).state, "S1.ok")
        XCTAssertEqual(engine.sleepDuration(minutes: 540, age: 18).state, "S1.ok")
    }

    func testSleepDurationOlderAndTeenBands() {
        XCTAssertEqual(engine.sleepDuration(minutes: 480, age: 65).state, "S1.ok")
        XCTAssertEqual(engine.sleepDuration(minutes: 481, age: 65).state, "S1.long")
        XCTAssertEqual(engine.sleepDuration(minutes: 419, age: 70).state, "S1.short")
        XCTAssertEqual(engine.sleepDuration(minutes: 479, age: 16).state, "S1.short")
        XCTAssertEqual(engine.sleepDuration(minutes: 480, age: 16).state, "S1.ok")
        XCTAssertEqual(engine.sleepDuration(minutes: 600, age: 17).state, "S1.ok")
        XCTAssertEqual(engine.sleepDuration(minutes: 601, age: 14).state, "S1.long")
    }

    func testSleepDurationWithoutAgeUsesAdultBandAndGap() {
        let r = engine.sleepDuration(minutes: 380, age: nil)
        XCTAssertEqual(r.state, "S1.short")
        XCTAssertEqual(r.values["gap"], .duration(40))
        XCTAssertTrue(r.facts.contains { $0.label == .ageAssumed })
        XCTAssertEqual(engine.sleepDuration(minutes: 541, age: nil).state, "S1.long")
    }

    // MARK: S2

    func testEfficiencyBoundaries() {
        XCTAssertNil(engine.efficiency(night(asleep: 400)), "hidden without in-bed data")
        XCTAssertEqual(engine.efficiency(night(asleep: 85, inBed: 100))?.state, "S2.good")
        XCTAssertEqual(engine.efficiency(night(asleep: 84.6, inBed: 100))?.state, "S2.good", "84.6 % rounds to 85")
        XCTAssertEqual(engine.efficiency(night(asleep: 84.4, inBed: 100))?.state, "S2.fair")
        XCTAssertEqual(engine.efficiency(night(asleep: 75, inBed: 100))?.state, "S2.fair")
        XCTAssertEqual(engine.efficiency(night(asleep: 74, inBed: 100))?.state, "S2.low")
        XCTAssertEqual(engine.efficiency(night(asleep: 40, inBed: 100))?.state, "S2.low")
        XCTAssertEqual(engine.efficiency(night(asleep: 80, inBed: 100))?.values["awake_time"], .duration(20))
    }

    // MARK: S3

    func testAwakeningsBoundaries() {
        XCTAssertEqual(engine.awakenings(count: 0, age: 30)?.state, "S3.few")
        XCTAssertEqual(engine.awakenings(count: 0, age: 30)?.pool, [0, 2, 3])
        XCTAssertEqual(engine.awakenings(count: 1, age: 30)?.state, "S3.few")
        XCTAssertNil(engine.awakenings(count: 2, age: 30))
        XCTAssertEqual(engine.awakenings(count: 2, age: 65)?.state, "S3.few")
        XCTAssertNil(engine.awakenings(count: 3, age: 65))
        XCTAssertNil(engine.awakenings(count: 3, age: 30))
        XCTAssertEqual(engine.awakenings(count: 4, age: 30)?.state, "S3.many")
        XCTAssertEqual(engine.awakenings(count: 4, age: 70)?.state, "S3.many")
    }

    func testAwakeningsCountedFromSegments() {
        let s = date(2026, 11, 29, 23, 0)
        func seg(_ a: Double, _ b: Double, _ st: SleepStage) -> SleepSegment {
            SleepSegment(start: s.addingTimeInterval(a * 60), end: s.addingTimeInterval(b * 60), stage: st)
        }
        let segs = [
            seg(0, 100, .core), seg(100, 104, .awake),        // 4 min: not counted
            seg(104, 200, .deep), seg(200, 206, .awake),      // 6 min: counted
            seg(206, 300, .rem), seg(300, 303, .awake), seg(303.5, 306, .awake), // 3 + 2.5 merged = 6 min: counted
            seg(306, 420, .core), seg(420, 440, .awake),      // after final sleep: not counted
        ]
        let n = SleepMath.night(wakeDay: date(2026, 11, 30), segments: segs, minAwakeSeconds: 300, calendar: cal)!
        XCTAssertEqual(n.awakenings, 2)
        XCTAssertEqual(n.asleepMinutes, 100 + 96 + 94 + 114, accuracy: 0.01)
        XCTAssertNil(n.inBedMinutes)
        XCTAssertTrue(n.hasStages)
    }

    // MARK: S4

    func testREMRange() {
        XCTAssertNil(engine.rem(night(asleep: 400, rem: 81.6, core: 318.4)), "20.4 % rounds to 20")
        XCTAssertEqual(engine.rem(night(asleep: 400, rem: 84, core: 316))?.state, "S4.rem", "21 %")
        XCTAssertEqual(engine.rem(night(asleep: 400, rem: 120, core: 280))?.state, "S4.rem", "30 %")
        XCTAssertNil(engine.rem(night(asleep: 400, rem: 122.4, core: 277.6)), "30.6 % rounds to 31")
        XCTAssertNil(engine.rem(night(asleep: 400)), "no stages")
    }

    func testDeepComparedWithOwnBaseline() {
        let base = [60.0, 62, 58, 61, 59, 60, 60]  // mean 60, sd ≈ 1.29 → threshold 15
        XCTAssertEqual(engine.deep(tonight: 75, baseline: base).pool, [0, 3])
        XCTAssertEqual(engine.deep(tonight: 74, baseline: base).pool, [1, 3])
        XCTAssertEqual(engine.deep(tonight: 45, baseline: base).pool, [2, 3])
        XCTAssertEqual(engine.deep(tonight: 46, baseline: base).pool, [1, 3])
        XCTAssertEqual(engine.deep(tonight: 75, baseline: Array(base.prefix(6))).pool, [3], "needs 7 nights")
        // A noisy baseline raises the threshold to one SD.
        let noisy = [30.0, 90, 30, 90, 30, 90, 30, 90]  // sd ≈ 32
        XCTAssertEqual(engine.deep(tonight: 80, baseline: noisy).pool, [1, 3])
        XCTAssertEqual(engine.deep(tonight: 75, baseline: base).values["gap"], .duration(15))
    }

    // MARK: R1 · SRI

    func sleepBlocks(days: Int, from start: Date, bedHour: Double, hours: Double) -> [SleepSegment] {
        (0..<days).map { i in
            let s = cal.date(byAdding: .day, value: i, to: start)!.addingTimeInterval(bedHour * 3600)
            return SleepSegment(start: s, end: s.addingTimeInterval(hours * 3600), stage: .asleep)
        }
    }

    func testSRIPerfectlyRegularIs100() {
        let start = date(2026, 11, 1)
        let segs = sleepBlocks(days: 9, from: cal.date(byAdding: .day, value: -1, to: start)!, bedHour: 23, hours: 8)
        let days = (0..<7).map { cal.date(byAdding: .day, value: $0, to: start)! }
        let r = SleepMath.sri(segments: segs, days: days, minAsleepMinutes: 120, minValidDays: 4, calendar: cal)
        XCTAssertEqual(r?.value ?? -999, 100, accuracy: 0.001)
        XCTAssertEqual(r?.validDays, 7)
    }

    func testSRIFormulaOnShiftedDays() {
        // Day 1 asleep 00:00–08:00, day 2 asleep 08:00–16:00: same state only 16:00–24:00 (both awake)
        // → P = 480/1440 = 1/3 → SRI = −100 + 200/3.
        let d1 = date(2026, 11, 1), d2 = date(2026, 11, 2)
        let segs = [SleepSegment(start: d1, end: d1.addingTimeInterval(8 * 3600), stage: .core),
                    SleepSegment(start: d2.addingTimeInterval(8 * 3600), end: d2.addingTimeInterval(16 * 3600), stage: .deep)]
        let r = SleepMath.sri(segments: segs, days: [d1, d2], minAsleepMinutes: 120, minValidDays: 2, calendar: cal)
        XCTAssertEqual(r?.value ?? -999, -100 + 200.0 / 3, accuracy: 0.001)
    }

    func testSRIIgnoresDaysWithoutSleepData() {
        let start = date(2026, 11, 1)
        // Sleep 00:30–07:30 so each night lies inside one calendar day.
        var segs = sleepBlocks(days: 7, from: start, bedHour: 0.5, hours: 7)
        segs.remove(at: 3)  // watch off one night: that day has no sleep and is skipped
        let days = (0..<7).map { cal.date(byAdding: .day, value: $0, to: start)! }
        let r = SleepMath.sri(segments: segs, days: days, minAsleepMinutes: 120, minValidDays: 4, calendar: cal)
        XCTAssertNotNil(r)
        XCTAssertEqual(r?.validDays, 6)
        XCTAssertEqual(r?.value ?? -999, 100, accuracy: 0.001, "pairs touching the missing day are skipped")
        let few = SleepMath.sri(segments: Array(segs.prefix(2)), days: days, minAsleepMinutes: 120, minValidDays: 4, calendar: cal)
        XCTAssertNil(few, "needs 4 valid days")
    }

    func testSRIResultPools() {
        XCTAssertEqual(engine.sriResult(current: 82, previous: 78, validDays: 7).pool, [0, 1, 3])
        XCTAssertEqual(engine.sriResult(current: 82, previous: 78, validDays: 7).values["change"], .signedInt(4))
        XCTAssertEqual(engine.sriResult(current: 70, previous: 78, validDays: 7).pool, [2, 1])
        XCTAssertEqual(engine.sriResult(current: 78.2, previous: 78, validDays: 7).pool, [1, 3])
        XCTAssertEqual(engine.sriResult(current: 78, previous: nil, validDays: 7).pool, [1, 3])
        XCTAssertEqual(engine.sriResult(current: -12, previous: nil, validDays: 7).values["sri"], .int(0), "shown 0–100")
    }

    // MARK: R2 · social jet lag

    func nightWithMid(wakeDay: Date, midMinutes: Double) -> NightSummary {
        let mid = wakeDay.addingTimeInterval(midMinutes * 60)
        var n = night(asleep: 420)
        n.wakeDay = wakeDay
        n.sleepStart = mid.addingTimeInterval(-210 * 60)
        n.sleepEnd = mid.addingTimeInterval(210 * 60)
        return n
    }

    func testSocialJetlag() {
        // 2026-11-23 is a Monday.
        let days = (0..<7).map { cal.date(byAdding: .day, value: $0, to: date(2026, 11, 23))! }
        let nights = days.map { d -> NightSummary in
            let wd = cal.component(.weekday, from: d)
            return nightWithMid(wakeDay: d, midMinutes: (wd == 1 || wd == 7) ? 270 : 180)
        }
        let j = SleepMath.socialJetlag(nights: nights, minFree: 1, minWork: 2, calendar: cal)!
        XCTAssertEqual(j.hours, 1.5, accuracy: 0.001)
        XCTAssertEqual(engine.jetlagResult(hours: j.hours, free: j.free, work: j.work)?.state, "R2.jetlag")
        XCTAssertEqual(engine.jetlagResult(hours: 1.0, free: 240, work: 180)?.state, "R2.jetlag")
        XCTAssertNil(engine.jetlagResult(hours: 0.94, free: 236, work: 180))
        XCTAssertNil(SleepMath.socialJetlag(nights: Array(nights.prefix(5)), minFree: 1, minWork: 2, calendar: cal),
                     "Mon–Fri only: no free day")
    }

    // MARK: A1 · A2 · A3

    func testExerciseGoal() {
        XCTAssertEqual(engine.exercise(weekMinutes: 149).state, "A1.below")
        XCTAssertEqual(engine.exercise(weekMinutes: 149).values["gap"], .minutesUnit(1))
        XCTAssertEqual(engine.exercise(weekMinutes: 149.6).state, "A1.met", "rounded")
        XCTAssertEqual(engine.exercise(weekMinutes: 150).state, "A1.met")
        XCTAssertEqual(engine.exercise(weekMinutes: 400).state, "A1.met")
    }

    func testStepsPlateauByAge() {
        XCTAssertEqual(engine.steps(5999, age: 60).pool, [1, 2])
        XCTAssertEqual(engine.steps(5999, age: 60).values["gap"], .grouped(1))
        XCTAssertEqual(engine.steps(6000, age: 60).pool, [0, 2])
        XCTAssertEqual(engine.steps(7999, age: 59).pool, [1, 2])
        XCTAssertEqual(engine.steps(8000, age: 59).pool, [0, 2])
        XCTAssertEqual(engine.steps(7999, age: nil).pool, [1, 2], "no age: under-60 plateau")
        XCTAssertFalse(engine.steps(12000, age: 30).pool.contains(3), "distance line needs data v1 does not read")
    }

    func testDaylightPersonalComparison() {
        let base = Array(repeating: 40.0, count: 10)
        XCTAssertEqual(engine.daylight(minutes: 50, baseline: base).pool, [0, 3], "+25 % and +10 min")
        XCTAssertEqual(engine.daylight(minutes: 49, baseline: base).pool, [3], "+9 min only")
        XCTAssertEqual(engine.daylight(minutes: 30, baseline: base).pool, [1, 3], "−25 % and −10 min")
        XCTAssertEqual(engine.daylight(minutes: 31, baseline: base).pool, [3])
        XCTAssertEqual(engine.daylight(minutes: 90, baseline: Array(base.prefix(6))).pool, [3], "needs 7 days")
        let small = Array(repeating: 20.0, count: 10)
        XCTAssertEqual(engine.daylight(minutes: 29, baseline: small).pool, [3], "+45 % but only +9 min")
    }

    // MARK: B1 · H1

    func testBodySignalsZThreshold() {
        let today = date(2026, 11, 30)
        // Baseline days 7…34 alternate 58/62 (mean 60, sd ≈ 2.04); recent 7 days at a fixed value.
        func values(recent: Double) -> [Date: Double] {
            var v: [Date: Double] = [:]
            for i in 0..<7 { v[engine.day(today, plus: -i)] = recent }
            for i in 7..<35 { v[engine.day(today, plus: -i)] = i % 2 == 0 ? 58 : 62 }
            return v
        }
        let sd = SleepMath.sd((7..<35).map { $0 % 2 == 0 ? 58.0 : 62.0 })!
        let measured = engine.compare(.restingHeartRate, values: values(recent: 60 + 2 * sd), today: today)!
        XCTAssertEqual(measured.z, 2, accuracy: 1e-9)
        XCTAssertEqual(measured.baseline, 60, accuracy: 1e-9)
        // The threshold itself is inclusive: |z| ≥ 2.
        let atTwo = RulesEngine.MetricComparison(metric: .restingHeartRate, recent: 64, baseline: 60, z: 2.0)
        let minusTwo = RulesEngine.MetricComparison(metric: .respiratoryRate, recent: 13, baseline: 15, z: -2.0)
        XCTAssertEqual(engine.body(comparisons: [atTwo])?.state, "B1.different")
        XCTAssertEqual(engine.body(comparisons: [minusTwo])?.state, "B1.different")
        let below = engine.compare(.restingHeartRate, values: values(recent: 60 + 1.99 * sd), today: today)!
        XCTAssertEqual(engine.body(comparisons: [below])?.state, "B1.same")
        XCTAssertEqual(engine.body(comparisons: [below])?.pool, [1, 2, 3], "line 1 names three signals")
        let low = engine.compare(.hrv, values: values(recent: 60 - 2.5 * sd), today: today)!
        XCTAssertEqual(engine.body(comparisons: [below, low])?.values["metric"], .metrics([.hrv]))
        XCTAssertNil(engine.body(comparisons: []))
        var sparse = values(recent: 70)
        for i in 7..<25 { sparse[engine.day(today, plus: -i)] = nil }
        XCTAssertNil(engine.compare(.hrv, values: sparse, today: today), "needs 14 baseline days")
    }

    func testRestingHeartRate() {
        XCTAssertEqual(engine.restingHR(recent: 100, usual: nil).pool, [0])
        XCTAssertEqual(engine.restingHR(recent: 100.4, usual: nil).pool, [0], "rounded")
        XCTAssertEqual(engine.restingHR(recent: 101, usual: nil).pool, [2])
        XCTAssertEqual(engine.restingHR(recent: 60, usual: nil).pool, [0])
        XCTAssertEqual(engine.restingHR(recent: 59, usual: nil).pool, [3])
        XCTAssertEqual(engine.restingHR(recent: 62, usual: 65).pool, [1, 0])
        XCTAssertEqual(engine.restingHR(recent: 63, usual: 65).pool, [0])
    }

    // MARK: Score

    func testScore() {
        let perfect = night(asleep: 450, inBed: 480, rem: 100, deep: 70, core: 280, awakenings: 1)
        XCTAssertEqual(engine.score(night: perfect, age: 30).value, 100)
        // 6 h (1 h short → 60), efficiency 75 % → (75−50)/35·100 = 71.43, 2 wakes → 70, REM 25 % → 100
        let n = night(asleep: 360, inBed: 480, rem: 90, deep: 60, core: 210, awakenings: 2)
        let parts: [Double] = [60.0 * 50, 71.428_571 * 25, 70.0 * 15, 100.0 * 10]
        let expected: Double = parts.reduce(0, +) / 100
        XCTAssertEqual(engine.score(night: n, age: 30).value, Int(expected.rounded()))
        // Only duration available.
        XCTAssertEqual(engine.score(night: night(asleep: 300), age: 30).value, 20)
    }

    // MARK: Daily report end to end

    func testDailyReportFromSegments() {
        let today = date(2026, 11, 30)
        var snap = HealthSnapshot()
        snap.age = 40
        for i in 0..<30 {
            let wake = engine.day(today, plus: -i)
            let start = wake.addingTimeInterval(-30 * 60)
            snap.segments += [
                SleepSegment(start: start.addingTimeInterval(-10 * 60), end: start.addingTimeInterval(460 * 60), stage: .inBed),
                SleepSegment(start: start, end: start.addingTimeInterval(200 * 60), stage: .core),
                SleepSegment(start: start.addingTimeInterval(200 * 60), end: start.addingTimeInterval(270 * 60), stage: .deep),
                SleepSegment(start: start.addingTimeInterval(270 * 60), end: start.addingTimeInterval(370 * 60), stage: .rem),
                SleepSegment(start: start.addingTimeInterval(370 * 60), end: start.addingTimeInterval(450 * 60), stage: .core),
            ]
            snap.steps[wake] = 9000
            snap.exerciseMinutes[wake] = 25
        }
        let r = engine.daily(snapshot: snap, now: today.addingTimeInterval(9 * 3600))
        XCTAssertEqual(r.night?.asleepMinutes ?? 0, 450, accuracy: 0.01)
        XCTAssertEqual(r.sleepDuration?.state, "S1.ok")
        XCTAssertEqual(r.efficiency?.state, "S2.good")
        XCTAssertEqual(r.awakenings?.state, "S3.few")
        XCTAssertEqual(r.rem?.state, "S4.rem")         // 100/450 = 22 %
        XCTAssertEqual(r.deep?.pool, [1, 3])            // same as usual
        XCTAssertEqual(r.exercise?.state, "A1.met")     // 7 × 25 = 175
        XCTAssertEqual(r.steps?.pool, [0, 2])
        XCTAssertNil(r.daylight)
        let w = engine.weekly(snapshot: snap, now: today.addingTimeInterval(9 * 3600))
        XCTAssertEqual(w.sriValue ?? -999, 100, accuracy: 0.001)
        XCTAssertNil(w.jetlag)
        XCTAssertEqual(w.nights.count, 7)
    }
}
