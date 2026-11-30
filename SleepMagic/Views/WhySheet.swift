import SwiftUI

/// What a "Why am I saying this?" tap opens.
enum WhyItem: Identifiable {
    case insight(Insight)
    case score(ScoreResult)

    var id: String {
        switch self {
        case .insight(let i): return i.id
        case .score: return "score"
        }
    }
}

struct WhySheet: View {
    var item: WhyItem
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    content
                    NoticeFooter(notices: model.notices)
                }
                .padding(20)
            }
            .background(WashiBackground())
            .navigationTitle(LS("Why am I saying this?"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(LS("Done")) { dismiss() }
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder private var content: some View {
        switch item {
        case .insight(let i): insightContent(i)
        case .score(let s): scoreContent(s)
        }
    }

    private func insightContent(_ i: Insight) -> some View {
        let key = Presentation.ruleKey(i.result.state)
        let ev = AppModel.config.evidence(forRule: key)
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(Presentation.ruleName(key))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.gold)
                Text(model.stateTitle(i.result.state))
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.cream.opacity(0.7))
                Text(i.line)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Theme.cream)
                    .fixedSize(horizontal: false, vertical: true)
            }
            section(LS("Your numbers")) {
                VStack(spacing: 8) {
                    ForEach(Array(i.result.facts.enumerated()), id: \.offset) { _, f in
                        factRow(Presentation.factLabel(f), model.formatter.format(f.value))
                    }
                }
            }
            section(LS("How I decide")) {
                Text(Presentation.ruleText(key))
                    .fixedSize(horizontal: false, vertical: true)
                if let note = model.stateNote(i.result.state) {
                    Text(note).foregroundStyle(Theme.cream.opacity(0.7)).fixedSize(horizontal: false, vertical: true)
                }
            }
            if ev.own {
                ownRuleBadge
            }
            sourcesSection(ev.numbers)
        }
    }

    private func scoreContent(_ s: ScoreResult) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(LS("Moonlight charge")).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.gold)
                Text("\(s.value)").font(Theme.number(44)).foregroundStyle(Theme.goldLight)
            }
            section(LS("Your numbers")) {
                VStack(spacing: 8) {
                    ForEach(Array(s.parts.enumerated()), id: \.offset) { _, p in
                        factRow(Presentation.factLabel(Fact(label: p.label, value: .int(0))),
                                "\(Int(p.value.rounded())) × \(Int(p.weight))%")
                    }
                }
            }
            section(LS("How I decide")) {
                Text(LS("why.score")).fixedSize(horizontal: false, vertical: true)
            }
            ownRuleBadge
            sourcesSection([1, 2, 9])
        }
    }

    private var ownRuleBadge: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle.fill").foregroundStyle(Theme.seal)
            Text(LS("This is our own rule, not a medical standard."))
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 14, weight: .semibold))
        .foregroundStyle(Theme.cream)
        .glassCard(radius: 18, padding: 12)
    }

    @ViewBuilder
    private func sourcesSection(_ numbers: [Int]) -> some View {
        if numbers.isEmpty {
            section(LS("Sources")) {
                Text(LS("There is no standard threshold for this; it only compares you with your own usual."))
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            section(LS("Sources")) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(numbers, id: \.self) { n in
                        if let s = AppModel.config.sources[String(n)], let url = URL(string: s.url) {
                            Link(destination: url) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.title).foregroundStyle(Theme.cream).multilineTextAlignment(.leading)
                                    Text(s.url).font(.system(size: 11)).foregroundStyle(Theme.link).lineLimit(1)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.gold)
            c()
        }
        .font(.system(size: 15))
        .foregroundStyle(Theme.cream.opacity(0.9))
        .glassCard(radius: 22, padding: 14)
    }

    private func factRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(Theme.cream.opacity(0.75))
            Spacer(minLength: 12)
            Text(value).font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(Theme.cream)
                .multilineTextAlignment(.trailing)
        }
    }
}
