import SwiftUI
import SwiftData

/// In-app language switch (English / 简体中文 / 日本語 / follow system).
struct LanguagePicker: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppLocalization.storageKey, store: AppLocalization.store)
    private var choice: String = AppLanguageChoice.system.rawValue

    var body: some View {
        NavigationStack {
            List {
                row(.system, LS("Follow system"))
                row(.en, "English")
                row(.zhHans, "简体中文")
                row(.ja, "日本語")
            }
            .scrollContentBackground(.hidden)
            .background(WashiBackground())
            .navigationTitle(Text(verbatim: "Language · 语言 · 言語"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(LS("Done")) { dismiss() } }
            }
        }
        .presentationDetents([.medium])
    }

    private func row(_ c: AppLanguageChoice, _ title: String) -> some View {
        Button {
            AppLocalization.reopenSettingsAfterSwitch = UserDefaults.standard.bool(forKey: "sm.onboarded")
            AppLocalization.set(c)
            choice = c.rawValue
            dismiss()
        } label: {
            HStack {
                Text(verbatim: title).foregroundStyle(Theme.cream)
                Spacer()
                if AppLocalization.choice == c { Image(systemName: "checkmark").foregroundStyle(Theme.gold) }
            }
        }
        .listRowBackground(Color.white.opacity(0.06))
    }
}

enum SettingsRoute: Hashable {
    case reminders
}

/// The fourth tab (also opened by the "oioi" seal on Today).
struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var reminders = ReminderCenter.shared
    @Environment(\.modelContext) private var context
    @AppStorage("sm.ageBand") private var ageBand: String = ""
    @State private var path: [SettingsRoute] = Demo.screen == "reminders" ? [.reminders] : []
    @State private var showLanguage = false
    @State private var confirmDelete = false
    @State private var deleted = false

    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
            List {
                Section {
                    NavigationLink(value: SettingsRoute.reminders) {
                        HStack(spacing: 12) {
                            Image("PoseLantern").resizable().scaledToFit().frame(width: 34, height: 40).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(LS("Reminders")).foregroundStyle(Theme.cream)
                                Text(reminders.settings.anyOn ? LS("On") : LS("Off"))
                                    .font(.footnote).foregroundStyle(Theme.cream.opacity(0.7))
                            }
                        }
                    }
                    Button { showLanguage = true } label: {
                        HStack {
                            Label(LS("Language"), systemImage: "globe")
                            Spacer()
                            Text(currentLanguageName).foregroundStyle(Theme.cream.opacity(0.6))
                        }
                    }
                    Picker(selection: $ageBand) {
                        ForEach(AgeBand.allCases) { b in Text(b.label).tag(b.rawValue) }
                    } label: {
                        Label(LS("Age band"), systemImage: "person")
                    }
                } footer: {
                    Text(LS("The age band is used only when Apple Health has no date of birth."))
                }

                Section(LS("Apple Health")) {
                    ForEach(HealthService.Category.allCases) { c in
                        Button {
                            Task { try? await HealthService.shared.requestAuthorization(c); await model.refresh(context: context) }
                        } label: {
                            Label(categoryName(c), systemImage: "heart.text.square")
                        }
                    }
                    Text(LS("Apple shows each permission question once. To change access later, open the Settings app → Health → Data Access & Devices → OiOi Sleep Magic."))
                        .font(.footnote).foregroundStyle(Theme.cream.opacity(0.6))
                }

                Section(LS("How the moonlight charge works")) {
                    Text(LS("why.score")).font(.footnote)
                }

                Section(LS("Sources")) {
                    ForEach(sortedSources, id: \.n) { item in
                        let n = item.n
                        let s = item.source
                        if let url = URL(string: s.url) {
                            Link(destination: url) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("[\(n)] \(s.title)").font(.footnote).foregroundStyle(Theme.cream)
                                    Text(s.url).font(.caption2).foregroundStyle(Theme.link).lineLimit(1)
                                }
                            }
                        }
                    }
                    Text(LS("Rules marked “our own rule” (personal baselines, the 1-hour weekend reminder, the score) are product choices, not medical standards."))
                        .font(.footnote).foregroundStyle(Theme.cream.opacity(0.6))
                }

                Section(LS("Privacy")) {
                    Text(LS("OiOi Sleep Magic reads Apple Health only to calculate your lines on this iPhone. It has no account, no servers, no analytics and no iCloud sync. A small daily summary is kept on this device for trends and the widget."))
                        .font(.footnote)
                    ForEach(model.notices, id: \.self) { n in Text(n).font(.footnote).foregroundStyle(Theme.cream.opacity(0.7)) }
                }

                Section(LS("About")) {
                    Text("Made by Lixin Yin · OiOi")
                    HStack { Text(LS("Version")); Spacer(); Text(version).foregroundStyle(Theme.cream.opacity(0.6)) }
                }

                Section {
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label(LS("Delete data"), systemImage: "trash")
                    }
                    .id("bottom")
                } footer: {
                    Text(deleted ? LS("Deleted.") : LS("Deletes the summaries and settings this app keeps on your iPhone. Your Apple Health data is not changed."))
                }
            }
            .scrollContentBackground(.hidden)
            .background(WashiBackground())
            .foregroundStyle(Theme.cream)
            .navigationTitle(LS("Settings"))
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(for: SettingsRoute.self) { route in
                switch route {
                case .reminders: RemindersView()
                }
            }
            .task {
                guard Demo.scrollToBottom, Demo.screen == "settings" else { return }
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                proxy.scrollTo("bottom", anchor: .bottom)
            }
            }
            .confirmationDialog(LS("Delete data?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(LS("Delete data"), role: .destructive) {
                    model.deleteAllData(context: context)
                    deleted = true
                }
                Button(LS("Cancel"), role: .cancel) {}
            }
            .sheet(isPresented: $showLanguage) { LanguagePicker() }
            .onChange(of: ageBand) { _, _ in Task { await model.refresh(context: context) } }
        }
    }

    private struct SourceItem { var n: Int; var source: RulesConfig.Source }

    private var sortedSources: [SourceItem] {
        AppModel.config.sources.compactMap { k, v in Int(k).map { SourceItem(n: $0, source: v) } }.sorted { $0.n < $1.n }
    }

    private var currentLanguageName: String {
        switch AppLocalization.choice {
        case .system: return LS("Follow system")
        case .en: return "English"
        case .zhHans: return "简体中文"
        case .ja: return "日本語"
        }
    }

    private func categoryName(_ c: HealthService.Category) -> String {
        switch c {
        case .sleep: return LS("Ask for sleep access")
        case .activity: return LS("Ask for activity access")
        case .body: return LS("Ask for body-signal access")
        case .age: return LS("Ask for date of birth")
        }
    }
}
