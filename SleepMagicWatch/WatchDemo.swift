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
        return WatchPayload(score: 78, line: "昨晚睡了 7 小时 24 分，比平时早半小时入睡，深睡也比上周多。今晚照这个节奏就很好。",
                            asleepMinutes: 444, pose: "stretch",
                            moons: zero ? [0.4, -1, 0.6, 0.7, 0.5, 0.8, 0.78] : [1, 0.8, -1, 0.6, 1, 0.9, 0.78],
                            bedtimeTarget: 1350, bedtimeReminder: 1320, lang: "zh-Hans", updated: Date())
        #else
        return nil
        #endif
    }
}
