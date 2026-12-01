import SwiftUI

@main
struct SleepMagicWatchApp: App {
    @StateObject private var store = WatchStore.shared

    init() {
        WatchStore.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            WatchRoot()
                .environmentObject(store)
                .tint(WTheme.gold)
        }
        // iPhone reminders are mirrored to the watch; these draw them with the capybara.
        WKNotificationScene(controller: CapyNotificationController.self, category: "sm.bedtime")
        WKNotificationScene(controller: CapyNotificationController.self, category: "sm.morning")
        WKNotificationScene(controller: CapyNotificationController.self, category: "sm.weekly")
    }
}
