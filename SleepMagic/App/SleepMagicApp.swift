import SwiftUI
import SwiftData

@main
struct SleepMagicApp: App {
    private let container: ModelContainer
    @StateObject private var model = AppModel()

    init() {
        AppLocalization.install()
        container = Persistence.makeContainer()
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
            if onboarded || Demo.active {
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
    @State private var tab: AppTab = Demo.initialTab
    @State private var showSettings = false
    @EnvironmentObject private var model: AppModel

    var body: some View {
        TabView(selection: $tab) {
            TodayView(showSettings: $showSettings)
                .tabItem { Label(LS("Today"), systemImage: "moon.fill") }
                .tag(AppTab.today)
            TrendsView()
                .tabItem { Label(LS("Trends"), systemImage: "chart.xyaxis.line") }
                .tag(AppTab.trends)
            WeeklyView()
                .tabItem { Label(LS("Weekly"), systemImage: "doc.richtext") }
                .tag(AppTab.weekly)
        }
        .sheet(isPresented: $showSettings) { SettingsView().environmentObject(model) }
    }
}
