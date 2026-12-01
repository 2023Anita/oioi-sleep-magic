import SwiftUI
import SwiftData

@main
struct SleepMagicApp: App {
    private let container: ModelContainer
    @StateObject private var model = AppModel()

    init() {
        AppLocalization.install()
        WatchBridge.shared.activate()
        container = Persistence.makeContainer(inMemory: Demo.active)
    }

    var body: some Scene {
        WindowGroup {
            LocalizedRoot()
                .environmentObject(model)
                .tint(Theme.gold)
                .preferredColorScheme(.dark)
        }
        .modelContainer(container)
    }
}

/// Re-creates the UI in the chosen language whenever the in-app language changes.
struct LocalizedRoot: View {
    @AppStorage(AppLocalization.storageKey, store: AppLocalization.store)
    private var languageChoice: String = AppLanguageChoice.system.rawValue

    var body: some View {
        let code = AppLocalization.resolvedCode
        RootView()
            .environment(\.locale, AppLocalization.locale)
            .id("\(languageChoice)|\(code)")
    }
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("sm.onboarded") private var onboarded = false

    var body: some View {
        Group {
            if Demo.screen == "onboarding" {
                OnboardingView(startPage: Demo.onboardingPage) {}
            } else if Demo.screen == "widget" {
                WidgetPreviewScreen()
            } else if onboarded || Demo.active {
                MainTabView()
            } else {
                OnboardingView {
                    Task { await model.refresh(context: context) }
                }
            }
        }
        .task {
            if onboarded || Demo.active { await model.refresh(context: context) }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, onboarded, !Demo.active, model.hasLoadedOnce else { return }
            Task { await model.refresh(context: context) }
        }
    }
}

struct MainTabView: View {
    @State private var tab: AppTab = AppLocalization.reopenSettingsAfterSwitch ? .settings : Demo.initialTab
    @EnvironmentObject private var model: AppModel

    var body: some View {
        TabView(selection: $tab) {
            TodayView(openSettings: { tab = .settings })
                .tabItem { Label(LS("Today"), systemImage: "moon.fill") }
                .tag(AppTab.today)
            TrendsView()
                .tabItem { Label(LS("Trends"), systemImage: "chart.xyaxis.line") }
                .tag(AppTab.trends)
            WeeklyView()
                .tabItem { Label(LS("Weekly"), systemImage: "doc.richtext") }
                .tag(AppTab.weekly)
            SettingsView()
                .tabItem { Label(LS("Settings"), systemImage: "gearshape.fill") }
                .tag(AppTab.settings)
        }
        .onAppear { AppLocalization.reopenSettingsAfterSwitch = false }
    }
}

/// Debug demo only: the Home Screen widget drawn inside the app, for screenshots.
struct WidgetPreviewScreen: View {
    @EnvironmentObject private var model: AppModel

    private var snap: SharedSnapshot? {
        guard let d = model.daily else { return nil }
        return SharedSnapshot(score: d.score?.value, line: model.insight(d.sleepDuration)?.line ?? "", updated: Date())
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x3A4E86), Color(hex: 0x1B2748)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            // The small widget at the largest (170 pt) and smallest (148 pt, iPhone SE) sizes,
            // day and night art. systemSmall is the only family the widget supports.
            VStack(spacing: 22) {
                ForEach([CGFloat(170), 148], id: \.self) { side in
                    HStack(spacing: 18) {
                        ForEach([CapyPose.stretch, CapyPose.sleep], id: \.self) { pose in
                            MoonWidgetView(entry: MoonEntry(date: Date(), snapshot: snap, pose: pose))
                                .padding(side > 160 ? 16 : 14)
                                .frame(width: side, height: side)
                                .background(MoonWidgetView.background(night: pose == .sleep))
                                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        }
                    }
                }
            }
        }
    }
}
