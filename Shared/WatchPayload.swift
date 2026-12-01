import Foundation

/// What the Apple Watch app and its complications show. Computed on the iPhone (the watch
/// never reads HealthKit), sent over WatchConnectivity as the application context, and kept
/// in the watch's App Group so the complications can read it.
struct WatchPayload: Codable, Equatable {
    var score: Int?
    var line: String
    var asleepMinutes: Double?
    /// `CapyPose` raw value for last night's result.
    var pose: String
    /// Lit fraction of each of the last 7 nights' moons, oldest first; -1 = no data.
    var moons: [Double]
    /// Bedtime target and the reminder time, in minutes after midnight (nil = reminder off).
    var bedtimeTarget: Int?
    var bedtimeReminder: Int?
    /// "en", "zh-Hans" or "ja".
    var lang: String
    var updated: Date

    static let contextKey = "payload"
    static let clearKey = "clear"
    private static let storeKey = "sm.watch.payload"

    static var defaults: UserDefaults { UserDefaults(suiteName: SharedSnapshot.appGroup) ?? .standard }

    static func load() -> WatchPayload? {
        guard let data = defaults.data(forKey: storeKey) else { return nil }
        return decode(data)
    }

    static func decode(_ data: Data) -> WatchPayload? {
        try? JSONDecoder().decode(WatchPayload.self, from: data)
    }

    func encoded() -> Data? { try? JSONEncoder().encode(self) }

    func save() {
        if let data = encoded() { Self.defaults.set(data, forKey: Self.storeKey) }
    }

    static func clear() { defaults.removeObject(forKey: storeKey) }

    var capyPose: CapyPose { CapyPose(rawValue: pose) ?? .idle }
    var fullMoons: Int { moons.filter { $0 >= 0.999 }.count }
}
