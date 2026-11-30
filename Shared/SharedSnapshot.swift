import Foundation

/// What the Home Screen widget shows, written by the app into the App Group.
struct SharedSnapshot: Codable, Equatable {
    var score: Int?
    var line: String
    var updated: Date

    static let appGroup = "group.com.oioiacademy.sleepmagic"
    private static let key = "sm.widget.snapshot"

    static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    static func load() -> SharedSnapshot? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(SharedSnapshot.self, from: data)
    }

    static func save(_ s: SharedSnapshot) {
        if let data = try? JSONEncoder().encode(s) { defaults.set(data, forKey: key) }
    }

    static func clear() { defaults.removeObject(forKey: key) }
}

/// The capybara's poses. The first four are v1 art (also in the widget); the rest are the
/// v2 poses (app only, except `tuck`, which the widget uses at night).
enum CapyPose: String, CaseIterable {
    case sleep, wake, stretch, tired
    case idle, yawn, wave, lantern, read, tuck, sunbathe, walk, tilt, suitcase, cheer

    var imageName: String {
        switch self {
        case .sleep: return "PoseSleep"
        case .wake: return "PoseWake"
        case .stretch: return "PoseStretch"
        case .tired: return "PoseTired"
        case .idle: return "PoseIdle"
        case .yawn: return "PoseYawn"
        case .wave: return "PoseWave"
        case .lantern: return "PoseLantern"
        case .read: return "PoseRead"
        case .tuck: return "PoseTuck"
        case .sunbathe: return "PoseSunbathe"
        case .walk: return "PoseWalk"
        case .tilt: return "PoseTilt"
        case .suitcase: return "PoseSuitcase"
        case .cheer: return "PoseCheer"
        }
    }

    /// Eyes-closed twin drawn for blinking (same canvas, so the swap lines up).
    var blinkImageName: String? { self == .idle ? "PoseIdleBlink" : nil }

    /// 21:00–05:59 asleep, 06:00–09:59 waking up, otherwise stretching.
    static func forTime(_ date: Date, calendar: Calendar = .current) -> CapyPose {
        let h = calendar.component(.hour, from: date)
        if h >= 21 || h < 6 { return .sleep }
        if h < 10 { return .wake }
        return .stretch
    }
}
