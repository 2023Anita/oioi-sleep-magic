import SwiftUI

/// What the app does → Health permission per category → optional age band → disclaimer.
struct OnboardingView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("sm.onboarded") private var onboarded = false
    @AppStorage("sm.ageBand") private var ageBand: String = ""
    @State private var page: Int
    @State private var asked: Set<HealthService.Category> = []
    @State private var showLanguage = false
    var onFinish: () -> Void

    init(startPage: Int = 0, onFinish: @escaping () -> Void) {
        _page = State(initialValue: startPage)
        self.onFinish = onFinish
    }

    var body: some View {
        ZStack {
            WashiBackground()
            // Page dots live in their own bar under the pages (not floating over them), so they
            // never sit on top of text on small screens or with large Dynamic Type.
            VStack(spacing: 0) {
                TabView(selection: $page) {
                    welcome.tag(0)
                    permissions.tag(1)
                    age.tag(2)
                    disclaimer.tag(3)
                    reminder.tag(4)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                pageDots
            }
        }
        .foregroundStyle(Theme.cream)
        .sheet(isPresented: $showLanguage) { LanguagePicker().environmentObject(model) }
    }

    private static let pageCount = 5

    private var pageDots: some View {
        HStack(spacing: 9) {
            ForEach(0..<Self.pageCount, id: \.self) { i in
                Circle()
                    .fill(i == page ? Theme.gold : Theme.cream.opacity(0.35))
                    .frame(width: 7, height: 7)
                    .onTapGesture { withAnimation { page = i } }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Capsule().fill(Theme.night.opacity(0.7)))
        .padding(.top, 8).padding(.bottom, 6)
        .frame(maxWidth: .infinity)
        .background(Theme.night.opacity(0.55).ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Theme.cream.opacity(0.08)).frame(height: 1) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(page + 1) / \(Self.pageCount)")
    }

    private func pageFrame<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) { c() }
                .padding(.horizontal, 24)
                .padding(.top, 40)
                .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private func next(_ label: String = LS("Continue"), action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .scaledFont(17, .semibold)
                .foregroundStyle(Theme.night)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(Capsule().fill(Theme.gold))
        }
        .padding(.top, 8)
    }

    // MARK: Pages

    private var welcome: some View {
        pageFrame {
            HStack {
                Spacer()
                Button { showLanguage = true } label: {
                    Image(systemName: "globe").scaledFont(20).foregroundStyle(Theme.link)
                }
                .accessibilityLabel(LS("Language"))
            }
            HStack {
                Spacer()
                CapyView(pose: .wave, height: 190, fx: .stars)
                Spacer()
            }
            (Text("OiOi ").foregroundStyle(Theme.gold) + Text(LS("Sleep Magic")))
                .scaledFont(30, .heavy)
            Text(LS("Your Apple Health data, turned into one friendly line a day."))
                .scaledFont(18, .semibold)
            bullet("moon.stars.fill", LS("Reads your sleep, activity and body signals from Apple Health (read only)."))
            bullet("text.book.closed.fill", LS("Compares them with published standards or with your own usual, never with guesses."))
            bullet("questionmark.circle.fill", LS("Every line has “Why am I saying this?” with the numbers, the rule and the source."))
            bullet("lock.fill", LS("Everything is calculated on your iPhone. No account, no servers, no tracking."))
            Text(LS("Created by an anesthesiologist."))
                .scaledFont(13).foregroundStyle(Theme.cream.opacity(0.65))
            next { withAnimation { page = 1 } }
        }
    }

    private var permissions: some View {
        pageFrame {
            HStack(alignment: .bottom) {
                Text(LS("Choose what to share")).scaledFont(26, .heavy).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                CapyView(pose: .read, height: 70, interactive: false).frame(width: 80)
            }
            Text(LS("Apple asks once per category. Allow what you like; cards without data simply stay hidden."))
                .scaledFont(15).foregroundStyle(Theme.cream.opacity(0.8))
            if !HealthService.isAvailable {
                Text(LS("Apple Health is not available on this device.")).foregroundStyle(Theme.seal)
            }
            ForEach(HealthService.Category.allCases) { c in
                permissionRow(c)
            }
            next { withAnimation { page = 2 } }
        }
    }

    private func permissionRow(_ c: HealthService.Category) -> some View {
        let (icon, title, text): (String, String, String) = {
            switch c {
            case .sleep: return ("bed.double.fill", LS("Sleep"), LS("Sleep stages and time in bed, for last night's line, the hills and the score."))
            case .activity: return ("figure.walk", LS("Activity"), LS("Steps, exercise minutes and time in daylight."))
            case .body: return ("heart.fill", LS("Body signals"), LS("Resting heart rate, HRV, respiratory rate, wrist temperature and blood oxygen, compared only with your own usual."))
            case .age: return ("person.fill", LS("Age"), LS("Your date of birth, only to pick the right age band for sleep and steps."))
            }
        }()
        let done = asked.contains(c)
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).scaledFont(20).foregroundStyle(Theme.gold).frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).scaledFont(16, .semibold)
                Text(text).scaledFont(13).foregroundStyle(Theme.cream.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button {
                Task {
                    try? await HealthService.shared.requestAuthorization(c)
                    asked.insert(c)
                }
            } label: {
                Text(done ? LS("Asked") : LS("Allow"))
                    .scaledFont(14, .semibold)
                    .foregroundStyle(done ? Theme.cream : Theme.night)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Capsule().fill(done ? Color.white.opacity(0.15) : Theme.gold))
            }
            .disabled(!HealthService.isAvailable)
        }
        .glassCard(radius: 22, padding: 14)
    }

    private var age: some View {
        pageFrame {
            HStack(alignment: .bottom) {
                Text(LS("Your age band (optional)")).scaledFont(26, .heavy).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                CapyView(pose: .idle, height: 76, interactive: false).frame(width: 64)
            }
            Text(LS("Only used if Apple Health has no date of birth. It picks the sleep range (NSF) and the steps plateau (Paluch 2022) for your age. Without it, the adult ranges are used."))
                .scaledFont(15).foregroundStyle(Theme.cream.opacity(0.8))
            ForEach(AgeBand.allCases) { b in
                Button { ageBand = b.rawValue } label: {
                    HStack {
                        Text(b.label).scaledFont(16, .semibold)
                        Spacer()
                        if ageBand == b.rawValue { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.gold) }
                    }
                    .foregroundStyle(Theme.cream)
                    .glassCard(radius: 18, padding: 14)
                }
                .buttonStyle(.plain)
            }
            next { withAnimation { page = 3 } }
        }
    }

    private var disclaimer: some View {
        pageFrame {
            HStack(alignment: .bottom) {
                Text(LS("Before you start")).scaledFont(26, .heavy).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                CapyView(pose: .tilt, height: 76, interactive: false).frame(width: 64)
            }
            ForEach(model.notices, id: \.self) { n in
                bullet("info.circle.fill", n)
            }
            Text(LS("If something feels wrong, talk to a doctor. OiOi only points out “different from usual”; it never diagnoses."))
                .scaledFont(14).foregroundStyle(Theme.cream.opacity(0.75))
            next(LS("I understand")) { withAnimation { page = 4 } }
        }
    }

    /// Last step: the only place the app asks for notification permission (and only on "Yes").
    private var reminder: some View {
        pageFrame {
            HStack {
                Spacer()
                CapyView(pose: .lantern, height: 200, fx: .lantern)
                Spacer()
            }
            Text(LS("Shall I remind you before bed?")).scaledFont(26, .heavy)
                .fixedSize(horizontal: false, vertical: true)
            Text(LS("Before your usual bedtime, a little lantern lights up: one quiet notification a night, with no health numbers. You can change it anytime in Settings → Reminders."))
                .scaledFont(15).foregroundStyle(Theme.cream.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
            next(LS("Yes, remind me")) {
                Task {
                    let rc = ReminderCenter.shared
                    if await rc.requestPermission() { rc.settings.bedtimeOn = true }
                    finish()
                }
            }
            Button { finish() } label: {
                Text(LS("Not now"))
                    .scaledFont(16, .semibold)
                    .foregroundStyle(Theme.link)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
        }
    }

    private func finish() {
        guard !Demo.active else { return }
        onboarded = true
        onFinish()
    }

    private func bullet(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).foregroundStyle(Theme.gold).frame(width: 22)
            Text(text).scaledFont(15).fixedSize(horizontal: false, vertical: true)
        }
    }
}
