import Foundation
import SwiftUI
import UserNotifications

/// Local-notification reminders: stores the settings, asks permission only when the user
/// turns a reminder on (or says yes in onboarding), and reschedules the next 14 days of
/// one-per-day notifications on every app open and every settings change.
/// No network, no voice, default sound only, normal interruption level (respects Focus),
/// and the text never contains health numbers.
@MainActor
final class ReminderCenter: ObservableObject {
    static let shared = ReminderCenter()
    private static let key = "sm.reminders"

    @Published var settings: ReminderSettings {
        didSet {
            guard settings != oldValue else { return }
            save()
        }
    }
    @Published private(set) var authorization: UNAuthorizationStatus = .notDetermined
    /// Average sleep onset (minutes after midnight) of the last 14 nights, set after each refresh.
    @Published private(set) var autoOnset: Int?

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let s = try? JSONDecoder().decode(ReminderSettings.self, from: data) {
            settings = s
        } else {
            settings = ReminderSettings()
        }
        if Demo.active {
            // Screenshot demo: show the page with Moonrise and the morning card on.
            settings = ReminderSettings()
            settings.bedtimeOn = true
            settings.morningOn = true
            authorization = .authorized
        }
    }

    private func save() {
        guard !Demo.active else { return }
        if let data = try? JSONEncoder().encode(settings) { UserDefaults.standard.set(data, forKey: Self.key) }
    }

    var targetBedtime: Int { ReminderPlanner.targetBedtime(settings, autoOnset: autoOnset) }
    var bedtimeFire: Int { ReminderPlanner.bedtimeFireMinutes(settings, autoOnset: autoOnset) }

    func refreshAuthorization() async {
        guard !Demo.active else { return }
        authorization = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Asks once (iOS shows the alert only the first time). Returns whether reminders may show.
    @discardableResult
    func requestPermission() async -> Bool {
        guard !Demo.active else { return true }
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        await refreshAuthorization()
        return granted || authorization == .authorized || authorization == .provisional
    }

    func updateAutoOnset(_ value: Int?) {
        autoOnset = value
    }

    /// Replaces every pending reminder with a fresh plan.
    func reschedule(now: Date = Date()) async {
        guard !Demo.active else { return }
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let ours = pending.map(\.identifier).filter { $0.hasPrefix(ReminderPlanner.idPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ours)
        await refreshAuthorization()
        guard settings.anyOn, authorization == .authorized || authorization == .provisional else { return }

        let lang = AppLocalization.resolvedCode
        let cal = Calendar.current
        for p in ReminderPlanner.plan(settings, autoOnset: autoOnset, now: now, calendar: cal) {
            guard let copy = AppModel.copy.reminder(p.kind, lang: lang), p.lineIndex < copy.lines.count else { continue }
            let content = UNMutableNotificationContent()
            content.title = copy.title
            content.body = copy.lines[p.lineIndex]
            content.sound = .default
            content.interruptionLevel = .active
            content.threadIdentifier = "sm." + p.kind.rawValue
            // The Apple Watch app draws its own capybara look for these categories.
            content.categoryIdentifier = "sm." + p.kind.rawValue
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: p.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: p.id, content: content, trigger: trigger))
        }
    }

    /// Settings → Delete data.
    func reset() {
        settings = ReminderSettings()
        UserDefaults.standard.removeObject(forKey: Self.key)
        let center = UNUserNotificationCenter.current()
        Task {
            let ids = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(ReminderPlanner.idPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}
