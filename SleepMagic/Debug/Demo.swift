import Foundation

/// Always-compiled hooks for the simulator screenshot demo. In Release every
/// hook is a constant; the demo itself (`DemoMode`, sample data) exists only in
/// Debug builds, so Release contains no demo data.
enum Demo {
    static var active: Bool {
        #if DEBUG
        return DemoMode.isActive
        #else
        return false
        #endif
    }

    static func clock(_ real: Date) -> Date {
        #if DEBUG
        return DemoMode.isActive ? DemoMode.clock : real
        #else
        return real
        #endif
    }

    static var initialTab: AppTab {
        #if DEBUG
        return DemoMode.initialTab
        #else
        return .today
        #endif
    }

    static func snapshot() -> HealthSnapshot? {
        #if DEBUG
        return DemoMode.isActive ? DemoMode.snapshot() : nil
        #else
        return nil
        #endif
    }
}
