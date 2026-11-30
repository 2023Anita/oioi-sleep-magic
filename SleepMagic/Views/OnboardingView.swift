import SwiftUI

/// What the app does → Health permission per category → optional age band → disclaimer.
struct OnboardingView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("sm.onboarded") private var onboarded = false
    @AppStorage("sm.ageBand") private var ageBand: String = ""
    @State private var page = 0
    @State private var asked: Set<HealthService.Category> = []
    @State private var showLanguage = false
    var onFinish: () -> Void

    var body: some View {
        ZStack {
            WashiBackground()
            TabView(selection: $page) {
                welcome.tag(0)
                permissions.tag(1)
                age.tag(2)
                disclaimer.tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .interactive))
        }
        .foregroundStyle(Theme.cream)
        .sheet(isPresented: $showLanguage) { LanguagePicker().environmentObject(model) }
    }

    private func pageFrame<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) { c() }
                .padding(.horizontal, 24)
                .padding(.top, 40)
                .padding(.bottom, 80)
        }
        .scrollIndicators(.hidden)
    }

    private func next(_ label: String = LS("Continue"), action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 17, weight: .semibold))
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
                    Image(systemName: "globe").font(.system(size: 20)).foregroundStyle(Theme.link)
                }
                .accessibilityLabel(LS("Language"))
            }
            HStack {
                Spacer()
                PoseView(pose: .stretch, height: 190)
                Spacer()
            }
            (Text("OiOi ").foregroundStyle(Theme.gold) + Text(LS("Sleep Magic")))
                .font(.system(size: 30, weight: .heavy))
            Text(LS("Your Apple Health data, turned into one friendly line a day."))
                .font(.system(size: 18, weight: .semibold))
            bullet("moon.stars.fill", LS("Reads your sleep, activity and body signals from Apple Health (read only)."))
            bullet("text.book.closed.fill", LS("Compares them with published standards or with your own usual, never with guesses."))
            bullet("questionmark.circle.fill", LS("Every line has “Why am I saying this?” with the numbers, the rule and the source."))
            bullet("lock.fill", LS("Everything is calculated on your iPhone. No account, no servers, no tracking."))
            Text(LS("Created by an anesthesiologist."))
                .font(.system(size: 13)).foregroundStyle(Theme.cream.opacity(0.65))
            next { withAnimation { page = 1 } }
        }
    }

    private var permissions: some View {
        pageFrame {
            Text(LS("Choose what to share")).font(.system(size: 26, weight: .heavy))
            Text(LS("Apple asks once per category. Allow what you like; cards without data simply stay hidden."))
                .font(.system(size: 15)).foregroundStyle(Theme.cream.opacity(0.8))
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
            Image(systemName: icon).font(.system(size: 20)).foregroundStyle(Theme.gold).frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 16, weight: .semibold))
                Text(text).font(.system(size: 13)).foregroundStyle(Theme.cream.opacity(0.75))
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
                    .font(.system(size: 14, weight: .semibold))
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
            Text(LS("Your age band (optional)")).font(.system(size: 26, weight: .heavy))
            Text(LS("Only used if Apple Health has no date of birth. It picks the sleep range (NSF) and the steps plateau (Paluch 2022) for your age. Without it, the adult ranges are used."))
                .font(.system(size: 15)).foregroundStyle(Theme.cream.opacity(0.8))
            ForEach(AgeBand.allCases) { b in
                Button { ageBand = b.rawValue } label: {
                    HStack {
                        Text(b.label).font(.system(size: 16, weight: .semibold))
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
            Text(LS("Before you start")).font(.system(size: 26, weight: .heavy))
            ForEach(model.notices, id: \.self) { n in
                bullet("info.circle.fill", n)
            }
            Text(LS("If something feels wrong, talk to a doctor. OiOi only points out “different from usual”; it never diagnoses."))
                .font(.system(size: 14)).foregroundStyle(Theme.cream.opacity(0.75))
            next(LS("I understand")) {
                onboarded = true
                onFinish()
            }
        }
    }

    private func bullet(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).foregroundStyle(Theme.gold).frame(width: 22)
            Text(text).font(.system(size: 15)).fixedSize(horizontal: false, vertical: true)
        }
    }
}
