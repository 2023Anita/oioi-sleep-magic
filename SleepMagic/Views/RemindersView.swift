import SwiftUI
import UIKit

/// Settings → Reminders: three independent local notifications.
struct RemindersView: View {
    @ObservedObject private var rc = ReminderCenter.shared
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            Section {
                HStack(alignment: .center, spacing: 14) {
                    CapyView(pose: .lantern, height: 118, fx: .lantern)
                        .frame(width: 112)
                    Text(LS("A small lantern before bed, a fresh card in the morning, this week's moons on Sunday. Local notifications only."))
                        .font(.subheadline)
                        .foregroundStyle(Theme.cream.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
                .listRowBackground(Color.clear)
            }

            if rc.authorization == .denied {
                Section {
                    Text(LS("Notifications are turned off for OiOi in iOS Settings."))
                        .font(.subheadline)
                    Button(LS("Open Settings")) {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                }
                .listRowBackground(Color.white.opacity(0.06))
            }

            Section {
                Toggle(isOn: toggle(\.bedtimeOn)) {
                    Label(LS("Moonrise · before bed"), systemImage: "moon.stars.fill")
                }
                if rc.settings.bedtimeOn {
                    Picker(LS("Remind me"), selection: $rc.settings.bedtimeLeadMinutes) {
                        ForEach(ReminderSettings.leadChoices, id: \.self) { m in
                            Text(LS("{min} min before").filled(["min": "\(m)"])).tag(m)
                        }
                    }
                    Picker(LS("Bedtime"), selection: $rc.settings.bedtimeAuto) {
                        Text(LS("Auto")).tag(true)
                        Text(LS("Set a time")).tag(false)
                    }
                    .pickerStyle(.segmented)
                    if !rc.settings.bedtimeAuto {
                        DatePicker(LS("Target bedtime"), selection: timeBinding(\.bedtimeManualMinutes), displayedComponents: .hourAndMinute)
                    }
                }
            } footer: {
                if rc.settings.bedtimeOn { Text(bedtimeFooter) }
            }
            .listRowBackground(Color.white.opacity(0.06))

            Section {
                Toggle(isOn: toggle(\.morningOn)) {
                    Label(LS("Today's card is ready · morning"), systemImage: "sun.max.fill")
                }
                if rc.settings.morningOn {
                    DatePicker(LS("Time"), selection: timeBinding(\.morningMinutes), displayedComponents: .hourAndMinute)
                }
            }
            .listRowBackground(Color.white.opacity(0.06))

            Section {
                Toggle(isOn: toggle(\.weeklyOn)) {
                    Label(LS("This week's moons · Sunday 20:00"), systemImage: "moonphase.waxing.gibbous")
                }
            } footer: {
                Text(LS("Notifications never show health numbers on your lock screen. They use the default sound, follow your Focus settings and come at most once a day each."))
            }
            .listRowBackground(Color.white.opacity(0.06))
        }
        .scrollContentBackground(.hidden)
        .background(WashiBackground())
        .foregroundStyle(Theme.cream)
        .navigationTitle(LS("Reminders"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await rc.refreshAuthorization() }
        .onChange(of: rc.settings) { _, _ in Task { await rc.reschedule() } }
    }

    private var bedtimeFooter: String {
        let fire = LS("Reminder at {time} each night.").filled(["time": Self.clock(rc.bedtimeFire)])
        guard rc.settings.bedtimeAuto else { return fire }
        if rc.autoOnset != nil {
            return LS("Auto uses the average time you fell asleep over the last 14 nights: about {time}.")
                .filled(["time": Self.clock(rc.targetBedtime)]) + " " + fire
        }
        return LS("No sleep data yet, so Auto uses 23:00.") + " " + fire
    }

    static func clock(_ minutes: Int) -> String {
        String(format: "%02d:%02d", (minutes / 60) % 24, minutes % 60)
    }

    /// Turning a reminder on asks for notification permission first (only then).
    private func toggle(_ key: WritableKeyPath<ReminderSettings, Bool>) -> Binding<Bool> {
        Binding(
            get: { rc.settings[keyPath: key] },
            set: { on in
                guard on else { rc.settings[keyPath: key] = false; return }
                Task {
                    if await rc.requestPermission() { rc.settings[keyPath: key] = true }
                }
            })
    }

    private func timeBinding(_ key: WritableKeyPath<ReminderSettings, Int>) -> Binding<Date> {
        Binding(
            get: {
                let m = rc.settings[keyPath: key]
                return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
            },
            set: { d in
                let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                rc.settings[keyPath: key] = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            })
    }
}
