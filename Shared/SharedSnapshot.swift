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

/// Time-of-day mood used for the capybara art in the app and the widget.
enum CapyPose: String, CaseIterable {
    case sleep, wake, stretch, tired

    var imageName: String {
        switch self {
        case .sleep: return "PoseSleep"
        case .wake: return "PoseWake"
        case .stretch: return "PoseStretch"
        case .tired: return "PoseTired"
        }
    }

    /// 21:00–05:59 asleep, 06:00–09:59 waking up, otherwise stretching.
    static func forTime(_ date: Date, calendar: Calendar = .current) -> CapyPose {
        let h = calendar.component(.hour, from: date)
        if h >= 21 || h < 6 { return .sleep }
        if h < 10 { return .wake }
        return .stretch
    }
}
