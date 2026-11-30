import XCTest

final class ReminderTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }()
    lazy var copy = CopyBook.load(bundle: Bundle(for: ReminderTests.self))

    func date(_ d: Int, _ h: Int, _ m: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 11, day: d, hour: h, minute: m))!
    }

    func testReminderCopyHasNoNumbersAndFourLines() {
        for lang in ["en", "zh-Hans", "ja"] {
            for kind in ReminderKind.allCases {
                let r = copy.reminder(kind, lang: lang)
                XCTAssertNotNil(r, "\(lang) \(kind)")
                XCTAssertEqual(r?.lines.count, 4, "\(lang) \(kind)")
                XCTAssertFalse(r?.title.isEmpty ?? true)
                for line in (r?.lines ?? []) + [r?.title ?? ""] {
                    XCTAssertNil(line.rangeOfCharacter(from: .decimalDigits), "\(lang) \(kind): no numbers on the lock screen: \(line)")
                    XCTAssertFalse(line.contains("{"), "\(lang) \(kind): no placeholders")
                }
            }
        }
    }

    func testAverageOnsetWrapsAroundMidnight() {
        XCTAssertEqual(ReminderPlanner.averageOnset([date(1, 23, 30), date(2, 0, 30)], calendar: cal), 0)
        XCTAssertEqual(ReminderPlanner.averageOnset([date(1, 22, 0), date(2, 23, 0)], calendar: cal), 22 * 60 + 30)
        XCTAssertNil(ReminderPlanner.averageOnset([], calendar: cal))
    }

    func testBedtimeTargetAndLead() {
        var s = ReminderSettings()
        s.bedtimeOn = true
        XCTAssertEqual(ReminderPlanner.targetBedtime(s, autoOnset: nil), 23 * 60, "auto without data falls back to 23:00")
        XCTAssertEqual(ReminderPlanner.bedtimeFireMinutes(s, autoOnset: 10), 1420, "00:10 minus 30 min = 23:40")
        s.bedtimeAuto = false
        s.bedtimeManualMinutes = 22 * 60 + 30
        s.bedtimeLeadMinutes = 60
        XCTAssertEqual(ReminderPlanner.bedtimeFireMinutes(s, autoOnset: 10), 21 * 60 + 30)
    }

    func testPlanOnePerDayPerTypeAndOnlyFuture() {
        var s = ReminderSettings()
        s.bedtimeOn = true
        s.morningOn = true
        s.weeklyOn = true
        let now = date(30, 22, 45)   // Monday 2026-11-30, after today's 22:30 bedtime reminder
        let plan = ReminderPlanner.plan(s, autoOnset: nil, now: now, calendar: cal, days: 14)
        XCTAssertTrue(plan.allSatisfy { $0.fireDate > now })
        XCTAssertEqual(Set(plan.map(\.id)).count, plan.count, "unique ids")
        for kind in ReminderKind.allCases {
            let days = plan.filter { $0.kind == kind }.map { cal.startOfDay(for: $0.fireDate) }
            XCTAssertEqual(Set(days).count, days.count, "\(kind): at most one per day")
        }
        XCTAssertEqual(plan.filter { $0.kind == .bedtime }.count, 13, "today's 22:30 already passed")
        XCTAssertEqual(plan.filter { $0.kind == .morning }.count, 13)
        let weekly = plan.filter { $0.kind == .weekly }
        XCTAssertEqual(weekly.count, 2)
        XCTAssertTrue(weekly.allSatisfy { cal.component(.weekday, from: $0.fireDate) == 1 && cal.component(.hour, from: $0.fireDate) == 20 })
        XCTAssertNotEqual(weekly[0].lineIndex, weekly[1].lineIndex)
        let bed = plan.filter { $0.kind == .bedtime }.map(\.lineIndex)
        for (a, b) in zip(bed, bed.dropFirst()) { XCTAssertNotEqual(a, b, "lines rotate") }
        XCTAssertTrue(ReminderPlanner.plan(ReminderSettings(), autoOnset: nil, now: now, calendar: cal).isEmpty, "all off by default")
    }

    func testMoonPhasesDiffer() {
        let goal = 420.0
        XCTAssertEqual(MoonMath.litFraction(asleepMinutes: 468, goalMinutes: goal), 1)
        XCTAssertEqual(MoonMath.litFraction(asleepMinutes: 420, goalMinutes: goal), 1)
        let short = MoonMath.litFraction(asleepMinutes: 372, goalMinutes: goal)   // 6h12
        XCTAssertLessThan(short, 0.7)
        XCTAssertLessThan(MoonMath.litFraction(asleepMinutes: 330, goalMinutes: goal), short - 0.2)
        XCTAssertGreaterThan(MoonMath.litFraction(asleepMinutes: 0, goalMinutes: goal), 0)
    }
}
