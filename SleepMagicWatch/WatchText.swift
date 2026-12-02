import Foundation

/// The few words the watch draws itself, in the language the iPhone app uses
/// (the daily line itself comes from the phone, already in that language).
enum WT {
    static func lang(_ payload: WatchPayload?) -> String {
        if let l = payload?.lang, ["en", "zh-Hans", "ja"].contains(l) { return l }
        let pref = Locale.preferredLanguages.first ?? "en"
        if pref.hasPrefix("zh") { return "zh-Hans" }
        if pref.hasPrefix("ja") { return "ja" }
        return "en"
    }

    private static let table: [String: [String: String]] = [
        "goodMorning": ["en": "Good morning", "zh-Hans": "早安", "ja": "おはよう"],
        "goodEvening": ["en": "Good evening", "zh-Hans": "晚上好", "ja": "こんばんは"],
        "moonScore": ["en": "Moonlight score", "zh-Hans": "月光分数", "ja": "月あかりスコア"],
        "slept": ["en": "Slept {d}", "zh-Hans": "睡了 {d}", "ja": "{d} 眠りました"],
        "weekMoons": ["en": "This week's moons", "zh-Hans": "本周月相", "ja": "今週の月"],
        "fullMoons": ["en": "{n} full moons", "zh-Hans": "{n} 个满月", "ja": "満月 {n} 個"],
        "fullMoonsUnit": ["en": "full moons", "zh-Hans": "个满月", "ja": "回の満月"],
        "fullMoonsZero": ["en": "Your first full moon is on its way", "zh-Hans": "第一个满月，正在路上", "ja": "最初の満月はもうすぐ"],
        "fullMoonsShort": ["en": "{n} full this week", "zh-Hans": "本周 {n} 个满月", "ja": "今週の満月 {n}"],
        "bedtime": ["en": "Bedtime", "zh-Hans": "睡觉时间", "ja": "おやすみ時間"],
        "reminderAt": ["en": "I'll tap you at {t}", "zh-Hans": "{t} 我会轻轻震你一下", "ja": "{t} にそっとお知らせ"],
        "reminderOff": ["en": "Turn on the bedtime reminder in the iPhone app.", "zh-Hans": "在 iPhone 上打开睡前提醒，我就会准时叫你。", "ja": "iPhone アプリでおやすみリマインダーをオンにしてね。"],
        "offToBed": ["en": "OK, off to bed", "zh-Hans": "好，去睡了", "ja": "うん、寝るね"],
        "goodnight": ["en": "Goodnight. See you in the morning 🌙", "zh-Hans": "晚安，明早见 🌙", "ja": "おやすみ、また明日 🌙"],
        "openPhone": ["en": "Open OiOi Sleep on your iPhone once. I'll bring last night here.", "zh-Hans": "在 iPhone 上打开一次 OiOi 睡眠魔法师，我就把昨晚的结果带过来。", "ja": "iPhone で OiOi を一度開いてね。昨夜の結果を持ってくるよ。"],
        "seeWhy": ["en": "Reasons are on your iPhone", "zh-Hans": "依据在 iPhone 上看", "ja": "理由は iPhone で"],
        "noScore": ["en": "No sleep record last night", "zh-Hans": "昨晚没有睡眠记录", "ja": "昨夜の睡眠記録なし"],
        "lifestyle": ["en": "For everyday wellness, not medical advice.", "zh-Hans": "生活方式参考，不是医疗建议。", "ja": "生活の目安です。医療アドバイスではありません。"],
    ]

    static func s(_ key: String, _ lang: String, _ fill: [String: String] = [:]) -> String {
        var out = table[key]?[lang] ?? table[key]?["en"] ?? key
        for (k, v) in fill { out = out.replacingOccurrences(of: "{\(k)}", with: v) }
        return out
    }

    static func duration(_ minutes: Double, _ lang: String) -> String {
        let total = Int(minutes.rounded())
        let h = total / 60, m = total % 60
        switch lang {
        case "zh-Hans": return m == 0 ? "\(h) 小时" : "\(h) 小时 \(m) 分"
        case "ja": return m == 0 ? "\(h)時間" : "\(h)時間\(m)分"
        default: return m == 0 ? "\(h)h" : "\(h)h \(m)m"
        }
    }

    /// Compact "7h24" for complications.
    static func shortDuration(_ minutes: Double) -> String {
        let total = Int(minutes.rounded())
        return String(format: "%dh%02d", total / 60, total % 60)
    }

    static func clock(_ minutesAfterMidnight: Int) -> String {
        let m = (minutesAfterMidnight % 1440 + 1440) % 1440
        return String(format: "%d:%02d", m / 60, m % 60)
    }
}
