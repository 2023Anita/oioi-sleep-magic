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

    /// Which screen the demo opens ("today", "trends", "weekly", "settings", "reminders",
    /// "why", "onboarding", "widget").
    static var screen: String {
        #if DEBUG
        return DemoMode.isActive ? DemoMode.screen : ""
        #else
        return ""
        #endif
    }

    /// Scroll the opened screen to its end (QA of bottom insets).
    static var scrollToBottom: Bool {
        #if DEBUG
        return DemoMode.isActive && DemoMode.scrollToBottom
        #else
        return false
        #endif
    }

    /// Onboarding page to open in the demo.
    static var onboardingPage: Int {
        #if DEBUG
        return DemoMode.onboardingPage
        #else
        return 0
        #endif
    }

    /// Demo taps the capybara a couple of times (screen recording).
    static var autoTap: Bool {
        #if DEBUG
        return DemoMode.isActive && DemoMode.autoTap
        #else
        return false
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
