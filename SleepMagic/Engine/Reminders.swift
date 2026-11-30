import Foundation

// Pure planning for the local-notification reminders (no UserNotifications here, so it
// is unit-tested with the rules engine). The app turns the plan into requests.

enum ReminderKind: String, CaseIterable, Codable {
    case bedtime, morning, weekly
}

struct ReminderSettings: Codable, Equatable {
    /// "Moonrise": before a target bedtime. Turned on only after the user agrees in onboarding.
    var bedtimeOn = false
    var bedtimeLeadMinutes = 30
    /// Auto = average sleep-onset time of the last 14 nights (fallback 23:00).
    var bedtimeAuto = true
    /// Minutes after local midnight.
    var bedtimeManualMinutes = 23 * 60
    /// "Today's card is ready".
    var morningOn = false
    var morningMinutes = 8 * 60
    /// "This week's moons", Sundays 20:00.
    var weeklyOn = false

    static let leadChoices = [30, 45, 60]
    static let fallbackBedtime = 23 * 60
    static let weeklyMinutes = 20 * 60
    static let autoNights = 14

    var anyOn: Bool { bedtimeOn || morningOn || weeklyOn }
}

struct PlannedReminder: Equatable {
    var id: String
    var kind: ReminderKind
    var fireDate: Date
    var lineIndex: Int
}

enum ReminderPlanner {
    static let idPrefix = "sm.reminder."

    /// Average clock time (minutes after midnight) of sleep onsets, averaged around noon so
    /// 23:30 and 00:30 give 00:00 rather than 12:00.
    static func averageOnset(_ starts: [Date], calendar: Calendar) -> Int? {
        guard !starts.isEmpty else { return nil }
        let shifted = starts.map { d -> Double in
            let c = calendar.dateComponents([.hour, .minute], from: d)
            let m = Double((c.hour ?? 0) * 60 + (c.minute ?? 0))
            return (m - 720 + 1440).truncatingRemainder(dividingBy: 1440)
        }
        let avg = shifted.reduce(0, +) / Double(shifted.count)
        let back = Int((avg + 720).rounded()) % 1440
        return back
    }

    static func targetBedtime(_ s: ReminderSettings, autoOnset: Int?) -> Int {
        s.bedtimeAuto ? (autoOnset ?? ReminderSettings.fallbackBedtime) : s.bedtimeManualMinutes
    }

    static func bedtimeFireMinutes(_ s: ReminderSettings, autoOnset: Int?) -> Int {
        let lead = ReminderSettings.leadChoices.contains(s.bedtimeLeadMinutes) ? s.bedtimeLeadMinutes : 30
        return (targetBedtime(s, autoOnset: autoOnset) - lead + 1440) % 1440
    }

    /// One notification per type per day for the next `days` days (local, non-repeating, so the
    /// lines can rotate). Rescheduled every time the app opens or a setting changes.
    static func plan(_ s: ReminderSettings, autoOnset: Int?, now: Date, calendar: Calendar, days: Int = 14) -> [PlannedReminder] {
        var out: [PlannedReminder] = []
        let today = calendar.startOfDay(for: now)
        func at(_ day: Date, _ minutes: Int) -> Date? {
            calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)
        }
        func id(_ kind: ReminderKind, _ day: Date) -> String {
            let c = calendar.dateComponents([.year, .month, .day], from: day)
            return idPrefix + kind.rawValue + "." + String(format: "%04d%02d%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        }
        let all = [0, 1, 2, 3]
        for d in 0..<max(0, days) {
            guard let day = calendar.date(byAdding: .day, value: d, to: today) else { continue }
            if s.bedtimeOn, let f = at(day, bedtimeFireMinutes(s, autoOnset: autoOnset)), f > now {
                out.append(PlannedReminder(id: id(.bedtime, day), kind: .bedtime, fireDate: f,
                                           lineIndex: Rotation.pick(pool: all, state: "N1.bedtime", day: day, calendar: calendar)))
            }
            if s.morningOn, let f = at(day, s.morningMinutes), f > now {
                out.append(PlannedReminder(id: id(.morning, day), kind: .morning, fireDate: f,
                                           lineIndex: Rotation.pick(pool: all, state: "N2.morning", day: day, calendar: calendar)))
            }
            if s.weeklyOn, calendar.component(.weekday, from: day) == 1,
               let f = at(day, ReminderSettings.weeklyMinutes), f > now {
                let week = Int((Double(Rotation.dayNumber(day, calendar: calendar)) / 7).rounded(.down))
                out.append(PlannedReminder(id: id(.weekly, day), kind: .weekly, fireDate: f,
                                           lineIndex: ((week % 4) + 4) % 4))
            }
        }
        return out.sorted { $0.fireDate < $1.fireDate }
    }
}

/// How full a night's moon is drawn on the Weekly card.
enum MoonMath {
    /// 1 = full moon when the night reached the lower end of your recommended range;
    /// every 40 minutes short takes away 0.3 of the lit area (so 30–45 minutes short is a
    /// visibly thinner moon). Never fully dark, so a short night still shows a crescent.
    static func litFraction(asleepMinutes: Double, goalMinutes: Double) -> Double {
        let deficit = goalMinutes - asleepMinutes
        guard deficit > 0 else { return 1 }
        return max(0.06, 1 - deficit * 0.3 / 40)
    }
}
