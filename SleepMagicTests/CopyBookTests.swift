import XCTest

final class CopyBookTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }()
    lazy var copy = CopyBook.load(bundle: Bundle(for: CopyBookTests.self))

    let states = ["S1.ok", "S1.short", "S1.long", "S2.good", "S2.fair", "S2.low", "S3.few", "S3.many", "S4.rem", "S4.deep",
                  "R1.sri", "R2.jetlag", "A1.met", "A1.below", "A2.steps", "A3.daylight", "B1.same", "B1.different", "H1.rhr"]
    let knownKeys: Set<String> = ["duration", "gap", "efficiency", "awake_time", "count", "rem_time", "rem_pct", "deep_time",
                                  "sri", "change", "hours", "minutes", "steps", "distance", "metric", "value"]

    func day(_ d: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: d))! }

    func testEveryStateHasFourLinesInThreeLanguages() {
        for lang in ["en", "zh-Hans", "ja"] {
            XCTAssertEqual(copy.notices(lang: lang).count, 3, lang)
            for s in states {
                let st = copy.state(s, lang: lang)
                XCTAssertNotNil(st, "\(lang) \(s)")
                XCTAssertEqual(st?.lines.count, 4, "\(lang) \(s)")
                for line in st?.lines ?? [] {
                    for k in CopyBook.placeholders(in: line) {
                        XCTAssertTrue(knownKeys.contains(k), "\(lang) \(s): unknown {\(k)}")
                    }
                }
            }
        }
    }

    func testPlaceholdersMatchAcrossLanguages() {
        for s in states {
            for i in 0..<4 {
                let en = Set(CopyBook.placeholders(in: copy.state(s, lang: "en")!.lines[i]))
                XCTAssertEqual(en, Set(CopyBook.placeholders(in: copy.state(s, lang: "zh-Hans")!.lines[i])), "\(s) line \(i + 1)")
                XCTAssertEqual(en, Set(CopyBook.placeholders(in: copy.state(s, lang: "ja")!.lines[i])), "\(s) line \(i + 1)")
            }
        }
    }

    func testRotationNeverRepeatsOnConsecutiveDaysAndCoversPool() {
        for pool in [[0, 1, 2, 3], [0, 2, 3], [1, 3], [0, 3]] {
            var seen: [Int] = []
            for d in 1...pool.count {
                seen.append(Rotation.pick(pool: pool, state: "S1.ok", day: day(d), calendar: cal))
            }
            XCTAssertEqual(Set(seen), Set(pool), "every line once per cycle")
            for (a, b) in zip(seen, seen.dropFirst()) { XCTAssertNotEqual(a, b) }
        }
        // Deterministic.
        XCTAssertEqual(Rotation.pick(pool: [0, 1, 2, 3], state: "S2.good", day: day(5), calendar: cal),
                       Rotation.pick(pool: [0, 1, 2, 3], state: "S2.good", day: day(5), calendar: cal))
        XCTAssertEqual(Rotation.pick(pool: [2], state: "H1.rhr", day: day(9), calendar: cal), 2)
    }

    func testFillShortSleepInEachLanguage() {
        let r = RuleResult(state: "S1.short", pool: [0], values: ["duration": .duration(380), "gap": .duration(40)])
        XCTAssertEqual(copy.line(for: r, day: day(1), lang: "zh-Hans", calendar: cal)?.text,
                       "昨晚只睡了 6小时20分，比建议少了 40分钟，今天别把自己当超人哦。")
        XCTAssertEqual(copy.line(for: r, day: day(1), lang: "en", calendar: cal)?.text,
                       "Only 6h 20m last night, 40 min short of the goal. No need to be a superhero today.")
        XCTAssertEqual(copy.line(for: r, day: day(1), lang: "ja", calendar: cal)?.text,
                       "ゆうべは6時間20分だけ。目安より40分少なめ。今日は無理しすぎないでね。")
    }

    func testLinesWithMissingValuesAreSkipped() {
        // S3.few line 2 needs {count}; without it only the other lines are used.
        let r = RuleResult(state: "S3.few", pool: [0, 1, 2, 3], values: [:])
        for d in 1...8 {
            XCTAssertNotEqual(copy.line(for: r, day: day(d), lang: "en", calendar: cal)?.index, 1)
        }
        let none = RuleResult(state: "A2.steps", pool: [1], values: [:])
        XCTAssertNil(copy.line(for: none, day: day(1), lang: "en", calendar: cal))
    }

    func testFormatter() {
        let en = CopyFormatter(lang: "en"), zh = CopyFormatter(lang: "zh-Hans"), ja = CopyFormatter(lang: "ja")
        XCTAssertEqual(en.format(.duration(444)), "7h 24m")
        XCTAssertEqual(zh.format(.duration(444)), "7小时24分")
        XCTAssertEqual(ja.format(.duration(60)), "1時間")
        XCTAssertEqual(en.format(.duration(9)), "9 min")
        XCTAssertEqual(en.format(.grouped(8420)), "8,420")
        XCTAssertEqual(en.format(.grouped(10000)), "10,000")
        XCTAssertEqual(en.format(.signedInt(4)), "+4")
        XCTAssertEqual(en.format(.signedInt(-3)), "\u{2212}3")
        XCTAssertEqual(zh.format(.hours(1.5)), "1.5 小时")
        XCTAssertEqual(en.format(.hours(1.0)), "1 h")
        XCTAssertEqual(en.format(.percent(86)), "86%")
        XCTAssertEqual(ja.format(.durationRange(420, 540)), "7〜9時間")
        XCTAssertEqual(en.format(.clock(-25)), "23:35")
        XCTAssertEqual(en.format(.metrics([.hrv, .restingHeartRate])), "heart rate variability (HRV) and resting heart rate")
        // English lines that start with a value are capitalised.
        let r = RuleResult(state: "B1.different", pool: [1], values: ["metric": .metrics([.restingHeartRate])])
        XCTAssertEqual(CopyBook.load(bundle: Bundle(for: CopyBookTests.self)).line(for: r, day: day(1), lang: "en", calendar: cal)?.text,
                       "Resting heart rate looks a bit different these days. Note your recent sleep and mood.")
    }
}
