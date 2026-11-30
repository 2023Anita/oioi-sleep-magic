import Foundation

// Pure data types for the rules engine. No HealthKit, no UI: the engine is
// compiled into the app and into the unit-test bundle.

enum SleepStage: String, Codable, CaseIterable {
    case inBed, awake, core, deep, rem
    /// Asleep, stage not specified (older watchOS, iPhone-only or third-party sources).
    case asleep

    var isAsleep: Bool {
        switch self {
        case .core, .deep, .rem, .asleep: return true
        case .inBed, .awake: return false
        }
    }
}

struct SleepSegment: Codable, Hashable {
    var start: Date
    var end: Date
    var stage: SleepStage

    var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }
}

/// Body signals compared only with the user's own baseline (rule B1).
enum BodyMetric: String, Codable, CaseIterable, Hashable {
    case restingHeartRate, hrv, respiratoryRate, wristTemperature
}

/// Everything the engine needs, already read from HealthKit (or demo data).
/// Daily dictionaries are keyed by the start of the local day.
struct HealthSnapshot {
    var segments: [SleepSegment] = []
    var steps: [Date: Double] = [:]
    var exerciseMinutes: [Date: Double] = [:]
    var daylightMinutes: [Date: Double] = [:]
    var restingHR: [Date: Double] = [:]
    var hrv: [Date: Double] = [:]
    var respiratoryRate: [Date: Double] = [:]
    /// Apple's sleeping wrist temperature (°C, absolute nightly value).
    var wristTemperature: [Date: Double] = [:]
    /// Blood oxygen, percent 0–100 (display only).
    var oxygenSaturation: [Date: Double] = [:]
    /// Age in years: from Health date of birth, or the band chosen in onboarding.
    var age: Int?

    func values(for metric: BodyMetric) -> [Date: Double] {
        switch metric {
        case .restingHeartRate: return restingHR
        case .hrv: return hrv
        case .respiratoryRate: return respiratoryRate
        case .wristTemperature: return wristTemperature
        }
    }

    var isEmpty: Bool {
        segments.isEmpty && steps.isEmpty && exerciseMinutes.isEmpty && daylightMinutes.isEmpty
            && restingHR.isEmpty && hrv.isEmpty && respiratoryRate.isEmpty && wristTemperature.isEmpty
    }
}

/// A value the copy or the "Why" sheet shows. Formatted per language by `CopyFormatter`.
enum CopyValue: Equatable {
    case duration(Double)                 // minutes → 7h 24m
    case durationRange(Double, Double)    // minutes
    case percent(Double)                  // 0–100
    case percentRange(Double, Double)
    case int(Int)
    case grouped(Int)                     // 8,420
    case groupedRange(Int, Int)
    case signedInt(Int)                   // +4 / −3
    case hours(Double)                    // 1.5 h
    case minutesUnit(Double)              // 40 min
    case measure(Double, decimals: Int, unit: MeasureUnit)
    case measureRange(Double, Double, unit: MeasureUnit)
    case clock(Double)                    // minutes after local midnight (may exceed 1440)
    case metrics([BodyMetric])
    case years(Int)
    case text(String)                     // already localized
}

enum MeasureUnit: String, Equatable {
    case bpm, ms, breathsPerMinute, celsius, celsiusDelta, zScore, minutes
}

/// What the "Why am I saying this?" sheet lists under "Your numbers".
enum FactLabel: String, Equatable {
    case lastNightSleep, recommendedRange, ageUsed, ageAssumed
    case timeInBed, asleep, efficiency, awakeInBed
    case awakenings, awakeningsGoodMax, awakeningsManyMin
    case remTime, remShare, remRange
    case deepTime, deepUsual, deepDifference, baselineNights
    case sriThisWeek, sriLastWeek, sriChange, validDays
    case freeMidsleep, workMidsleep, jetlag
    case exerciseWeek, exerciseGoal
    case stepsYesterday, stepsPlateau
    case daylightDay, daylightUsual
    case metricRecent, metricBaseline, metricZ
    case restingHR7d, restingHRUsual, restingHRRange
    case score, scoreDuration, scoreEfficiency, scoreAwakenings, scoreREM
}

struct Fact: Equatable {
    var label: FactLabel
    var value: CopyValue
    /// For per-metric facts (B1): which metric.
    var metric: BodyMetric? = nil
}

/// The outcome of one rule: a state from the copy library, the lines that fit
/// (0-based indices into that state's 4 lines), the placeholder values and the
/// numbers behind it.
struct RuleResult: Equatable {
    var state: String
    var pool: [Int]
    var values: [String: CopyValue] = [:]
    var facts: [Fact] = []

    var rule: String { String(state.split(separator: ".").first ?? "") }
}
