import Foundation

/// Turns one night into three smooth "hill" layers (core, REM, deep) plus awake markers,
/// for the "Last night's hills" card. Heights are 0…1 of the drawing height.
struct HillProfile: Equatable {
    var core: [Double]
    var rem: [Double]
    var deep: [Double]
    /// x positions (0…1) of awake periods.
    var awake: [Double]
    var hasStages: Bool
    var start: Date
    var end: Date

    static func make(night: NightSummary, bins: Int = 48) -> HillProfile? {
        guard let s = night.sleepStart, let e = night.sleepEnd, e > s, bins > 2 else { return nil }
        // Include awake time before/after so the hills span the whole night.
        let span = e.timeIntervalSince(s)
        let binLen = span / Double(bins)
        var core = [Double](repeating: 0, count: bins)
        var rem = core, deep = core
        for seg in night.segments where seg.stage.isAsleep {
            let a = max(seg.start, s), b = min(seg.end, e)
            guard b > a else { continue }
            var i = Int(a.timeIntervalSince(s) / binLen)
            while i < bins {
                let bs = s.addingTimeInterval(Double(i) * binLen)
                let be = bs.addingTimeInterval(binLen)
                if bs >= b { break }
                let overlap = max(0, min(be, b).timeIntervalSince(max(bs, a))) / binLen
                switch seg.stage {
                case .deep: deep[i] += overlap
                case .rem: rem[i] += overlap
                default: core[i] += overlap
                }
                i += 1
            }
        }
        let awake = night.segments.filter { $0.stage == .awake && $0.duration >= 120 && $0.start >= s && $0.end <= e }
            .map { $0.start.addingTimeInterval($0.duration / 2).timeIntervalSince(s) / span }
        let hasStages = night.hasStages
        func shape(_ xs: [Double], base: Double, amp: Double) -> [Double] {
            smooth(xs.map { min(1, $0) }, radius: 2).map { base + amp * $0 }
        }
        if hasStages {
            return HillProfile(core: shape(zip(core, rem).map { $0 + $1 * 0.5 }, base: 0.22, amp: 0.55),
                               rem: shape(rem, base: 0.1, amp: 0.55),
                               deep: shape(deep, base: 0.04, amp: 0.6),
                               awake: awake, hasStages: true, start: s, end: e)
        }
        return HillProfile(core: shape(core, base: 0.2, amp: 0.5), rem: [], deep: [], awake: awake,
                           hasStages: false, start: s, end: e)
    }

    static func smooth(_ xs: [Double], radius: Int) -> [Double] {
        guard xs.count > 1, radius > 0 else { return xs }
        let weights = (-radius...radius).map { exp(-Double($0 * $0) / Double(2 * radius * radius / 2 + 1)) }
        return xs.indices.map { i in
            var acc = 0.0, wsum = 0.0
            for (k, w) in zip(-radius...radius, weights) {
                let j = i + k
                guard j >= 0 && j < xs.count else { continue }
                acc += xs[j] * w; wsum += w
            }
            return wsum > 0 ? acc / wsum : xs[i]
        }
    }
}
