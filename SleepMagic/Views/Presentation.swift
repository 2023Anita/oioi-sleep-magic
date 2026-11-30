import SwiftUI

/// Names and explanations shown around the copy lines (UI strings, not medical copy).
enum Presentation {
    /// Rule key for evidence lookup: S4 has two parts (REM, deep).
    static func ruleKey(_ state: String) -> String {
        switch state {
        case "S4.rem": return "S4R"
        case "S4.deep": return "S4D"
        default: return String(state.split(separator: ".").first ?? "")
        }
    }

    static func ruleName(_ key: String) -> String {
        switch key {
        case "S1": return LS("Sleep duration")
        case "S2": return LS("Sleep efficiency")
        case "S3": return LS("Night awakenings")
        case "S4R": return LS("REM sleep")
        case "S4D": return LS("Deep sleep")
        case "R1": return LS("Sleep regularity")
        case "R2": return LS("Weekend jet lag")
        case "A1": return LS("Weekly exercise")
        case "A2": return LS("Daily steps")
        case "A3": return LS("Daylight")
        case "B1": return LS("Body signals")
        case "H1": return LS("Resting heart rate")
        default: return key
        }
    }

    /// How the rule decides, in plain words.
    static func ruleText(_ key: String) -> String {
        LS("why.\(key)")
    }

    static func factLabel(_ f: Fact) -> String {
        let base: String
        switch f.label {
        case .lastNightSleep: base = LS("Asleep last night")
        case .recommendedRange: base = LS("Recommended for your age")
        case .ageUsed: base = LS("Age used")
        case .ageAssumed: base = LS("Age (not set, adult band assumed)")
        case .timeInBed: base = LS("Time in bed")
        case .asleep: base = LS("Time asleep")
        case .efficiency: base = LS("Sleep efficiency")
        case .awakeInBed: base = LS("Awake in bed")
        case .awakenings: base = LS("Awakenings longer than 5 min")
        case .awakeningsGoodMax: base = LS("Good: at most")
        case .awakeningsManyMin: base = LS("Many: at least")
        case .remTime: base = LS("REM time")
        case .remShare: base = LS("REM share of sleep")
        case .remRange: base = LS("Good-sleep REM range")
        case .deepTime: base = LS("Deep sleep last night")
        case .deepUsual: base = LS("Your usual deep sleep")
        case .deepDifference: base = LS("Difference")
        case .baselineNights: base = LS("Nights in your baseline")
        case .sriThisWeek: base = LS("Regularity this week")
        case .sriLastWeek: base = LS("Regularity last week")
        case .sriChange: base = LS("Change")
        case .validDays: base = LS("Days with sleep data")
        case .freeMidsleep: base = LS("Weekend mid-sleep")
        case .workMidsleep: base = LS("Weekday mid-sleep")
        case .jetlag: base = LS("Difference")
        case .exerciseWeek: base = LS("Exercise, last 7 days")
        case .exerciseGoal: base = LS("WHO weekly range")
        case .stepsYesterday: base = LS("Steps yesterday")
        case .stepsPlateau: base = LS("Benefit plateau for your age")
        case .daylightDay: base = LS("Time in daylight")
        case .daylightUsual: base = LS("Your usual (28 days)")
        case .metricRecent: base = LS("Last 7 days")
        case .metricBaseline: base = LS("Your baseline (28 days before)")
        case .metricZ: base = LS("Standard score (z)")
        case .restingHR7d: base = LS("Resting heart rate, 7-day average")
        case .restingHRUsual: base = LS("Your usual")
        case .restingHRRange: base = LS("Usual adult range")
        case .score: base = LS("Moonlight charge")
        case .scoreDuration: base = LS("Sleep duration")
        case .scoreEfficiency: base = LS("Sleep efficiency")
        case .scoreAwakenings: base = LS("Night awakenings")
        case .scoreREM: base = LS("REM sleep")
        }
        if let m = f.metric {
            return CopyFormatter(lang: AppLocalization.resolvedCode).metricName(m).capitalizedFirst + " · " + base
        }
        return base
    }

    /// Big number + small unit for metric cards ("1:12" + "h").
    static func bigDuration(_ minutes: Double) -> (String, String) {
        let m = Int(minutes.rounded())
        if m >= 60 { return (String(format: "%d:%02d", m / 60, m % 60), LS("hours")) }
        return ("\(m)", LS("min"))
    }

    static func dateTitle(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = AppLocalization.locale
        switch AppLocalization.resolvedCode {
        case "zh-Hans": f.dateFormat = "M月d日 · EEE"
        case "ja": f.dateFormat = "M月d日（EEE）"
        default: f.setLocalizedDateFormatFromTemplate("EEEMMMd")
        }
        return f.string(from: date)
    }

    static func shortDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = AppLocalization.locale
        f.setLocalizedDateFormatFromTemplate("MMMd")
        return f.string(from: date)
    }

    static func weekdayShort(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = AppLocalization.locale
        f.dateFormat = "EEE"
        return f.string(from: date)
    }

    static func clock(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }
}

extension String {
    var capitalizedFirst: String {
        guard let f = first else { return self }
        return f.uppercased() + dropFirst()
    }
}
