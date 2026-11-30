import Foundation

/// Mirrors Resources/rules.json. Thresholds live in data so they can be read,
/// reviewed and unit-tested without touching the engine.
struct RulesConfig: Codable {
    struct Source: Codable, Equatable {
        var title: String
        var url: String
    }
    struct Band: Codable, Equatable {
        var minAge: Int
        var maxAge: Int
        var minMinutes: Double
        var maxMinutes: Double
    }
    struct SleepDuration: Codable { var evidence: [Int]; var defaultAge: Int; var bands: [Band] }
    struct Efficiency: Codable { var evidence: [Int]; var goodMinPercent: Int; var lowMaxPercent: Int }
    struct Awakenings: Codable {
        var evidence: [Int]; var minAwakeSeconds: Double; var goodMax: Int; var goodMaxOlder: Int
        var olderAge: Int; var manyMin: Int
    }
    struct Rem: Codable { var evidence: [Int]; var minPercent: Double; var maxPercent: Double }
    struct Deep: Codable {
        var evidence: [Int]; var own: Bool; var baselineNights: Int; var minBaselineNights: Int
        var minDiffMinutes: Double; var minDiffSD: Double
    }
    struct SRI: Codable {
        var evidence: [Int]; var own: Bool; var days: Int; var minValidDays: Int
        var minAsleepMinutesPerDay: Double; var changeMin: Int
    }
    struct SocialJetlag: Codable {
        var evidence: [Int]; var own: Bool; var minHours: Double; var minFreeNights: Int; var minWorkNights: Int
    }
    struct Exercise: Codable { var evidence: [Int]; var weeklyGoalMinutes: Double; var weeklyUpperMinutes: Double }
    struct Steps: Codable { var evidence: [Int]; var olderAge: Int; var plateauOlder: [Int]; var plateauYounger: [Int] }
    struct Daylight: Codable {
        var evidence: [Int]; var own: Bool; var baselineDays: Int; var minBaselineDays: Int
        var moreRatio: Double; var lessRatio: Double; var minDiffMinutes: Double
    }
    struct Body: Codable {
        var evidence: [Int]; var own: Bool; var recentDays: Int; var baselineDays: Int
        var minRecentDays: Int; var minBaselineDays: Int; var zThreshold: Double
    }
    struct RestingHR: Codable {
        var evidence: [Int]; var minBpm: Double; var maxBpm: Double; var lowerThanUsualBpm: Double; var recentDays: Int
    }
    struct Score: Codable {
        struct Weights: Codable { var duration: Double; var efficiency: Double; var awakenings: Double; var rem: Double }
        var weights: Weights
        var durationPenaltyPerHourOutside: Double
        var efficiencyFloorPercent: Double
        var awakeningsBetween: Double
        var awakeningsMany: Double
        var remOutside: Double
    }

    var version: Int
    var sources: [String: Source]
    var sleepDuration: SleepDuration
    var efficiency: Efficiency
    var awakenings: Awakenings
    var rem: Rem
    var deep: Deep
    var sri: SRI
    var socialJetlag: SocialJetlag
    var exercise: Exercise
    var steps: Steps
    var daylight: Daylight
    var body: Body
    var restingHR: RestingHR
    var score: Score

    static func load(bundle: Bundle) -> RulesConfig {
        guard let url = bundle.url(forResource: "rules", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let cfg = try? JSONDecoder().decode(RulesConfig.self, from: data) else {
            fatalError("rules.json missing or invalid in bundle \(bundle.bundlePath)")
        }
        return cfg
    }

    /// Evidence numbers and whether the rule is our own choice, by rule id (S1, S2, …).
    func evidence(forRule rule: String) -> (numbers: [Int], own: Bool) {
        switch rule {
        case "S1": return (sleepDuration.evidence, false)
        case "S2": return (efficiency.evidence, false)
        case "S3": return (awakenings.evidence, false)
        case "S4R": return (rem.evidence, false)
        case "S4D": return (deep.evidence, deep.own)
        case "R1": return (sri.evidence, sri.own)
        case "R2": return (socialJetlag.evidence, socialJetlag.own)
        case "A1": return (exercise.evidence, false)
        case "A2": return (steps.evidence, false)
        case "A3": return (daylight.evidence, daylight.own)
        case "B1": return (body.evidence, body.own)
        case "H1": return (restingHR.evidence, false)
        default: return ([], false)
        }
    }
}
