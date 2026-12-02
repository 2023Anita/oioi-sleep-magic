import Foundation

/// Simulator screenshots only (`-SMWatchDemo`, `-SMWatchPage n`). Compiled out of Release.
enum WatchDemo {
    static var startPage: Int {
        #if DEBUG
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-SMWatchPage"), i + 1 < a.count, let n = Int(a[i + 1]) { return n }
        #endif
        return 0
    }

    static var payload: WatchPayload? {
        #if DEBUG
        let a = ProcessInfo.processInfo.arguments
        guard a.contains("-SMWatchDemo") else { return nil }
        let zero = a.contains("-SMWatchZero")
        var lang = "zh-Hans"
        if let i = a.firstIndex(of: "-SMWatchLang"), i + 1 < a.count { lang = a[i + 1] }
        let lines = [
            "zh-Hans": "昨晚睡了 7 小时 24 分，比平时早半小时入睡，深睡也比上周多。今晚照这个节奏就很好。",
            "en": "You slept 7h 24m, fell asleep half an hour earlier than usual, with more deep sleep than last week. Keep this rhythm tonight.",
            "ja": "昨夜は 7時間24分。いつもより30分早く眠れて、深い眠りも先週より増えたよ。今夜もこのリズムでいこう。",
        ]
        return WatchPayload(score: 78, line: lines[lang] ?? lines["en"]!,
                            asleepMinutes: 444, pose: "stretch",
                            moons: zero ? [0.4, -1, 0.6, 0.7, 0.5, 0.8, 0.78] : [1, 0.8, -1, 0.6, 1, 0.9, 0.78],
                            bedtimeTarget: 1350, bedtimeReminder: 1320, lang: lang, updated: Date())
        #else
        return nil
        #endif
    }
}
