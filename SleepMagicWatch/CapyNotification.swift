import SwiftUI
import UserNotifications
import WatchKit

/// Long-look for the iPhone's reminders on the watch: the capybara (lantern at bedtime,
/// waking up in the morning) above the reminder's own words. Text only, no sound added.
final class CapyNotificationController: WKUserNotificationHostingController<CapyNotificationView> {
    private var titleText = ""
    private var bodyText = ""
    private var category = "sm.bedtime"

    override var body: CapyNotificationView {
        CapyNotificationView(title: titleText, message: bodyText, category: category)
    }

    override func didReceive(_ notification: UNNotification) {
        let c = notification.request.content
        titleText = c.title
        bodyText = c.body
        category = c.categoryIdentifier
        setNeedsBodyUpdate()
    }
}

struct CapyNotificationView: View {
    var title: String
    var message: String
    var category: String
    @State private var start = Date()

    private var script: CapyScript {
        switch category {
        case "sm.bedtime": return .bedtime(goToBed: nil)
        case "sm.morning": return .morning(final: .stretch, celebrate: false)
        default: return .loop(.idle)
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            CapyRigView(script: script, start: start, height: 84)
                .frame(height: 92)
            if !title.isEmpty {
                Text(title).font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(WTheme.gold)
            }
            Text(message)
                .font(.system(size: 14, design: .rounded))
                .multilineTextAlignment(.center)
        }
        .onAppear { start = Date() }
    }
}
