import SwiftUI
import NemoCore

/// "Sezónní výzva" on Today: a themed set of household chores before Christmas, Easter, the
/// summer holidays… Accept = the chores are planned before the big day; "Teď ne" hides it.
struct SeasonalChallengeCard: View {
    @Environment(AppStore.self) private var store
    let challenge: SeasonalChallenge
    @State private var showAll = false

    var body: some View {
        let plan = challenge.plan(on: store.today)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(challenge.emoji).font(.title2)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Sezónní výzva").font(.caption.weight(.semibold)).foregroundStyle(Theme.brand.readable)
                    Text(challenge.title).font(.headline)
                }
            }
            Text(challenge.intro)
                .font(.footnote)
                .foregroundStyle(Theme.muted)
            let joined = store.challengeParticipants
            if !joined.isEmpty {
                HStack(spacing: 6) {
                    HStack(spacing: -7) {
                        ForEach(joined) { member in MemberAvatar(member: member, size: 22) }
                    }
                    Text(Czech.list(joined.map(\.displayName)) + (joined.count == 1 ? " už výzvu \(joined[0].past("přijal")). Přidáš se?" : " už výzvu přijali. Přidáš se?"))
                        .font(.footnote.weight(.medium))
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(plan.prefix(showAll ? plan.count : 3).enumerated()), id: \.offset) { _, item in
                    HStack(spacing: 6) {
                        Image(systemName: "sparkle").font(.caption2).foregroundStyle(Theme.home)
                        Text(item.chore.title).font(.subheadline)
                        Spacer(minLength: 4)
                        Text(CzechFormat.shortDate(item.date)).font(.caption).foregroundStyle(Theme.muted)
                    }
                }
                if plan.count > 3 {
                    Button(showAll ? "Méně" : "a další \(plan.count - 3)…") {
                        withAnimation(.snappy) { showAll.toggle() }
                    }
                    .font(.caption.weight(.medium))
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.brand.readable)
                }
            }
            HStack {
                Button {
                    withAnimation { store.acceptChallenge(challenge) }
                } label: {
                    Text(store.challengeParticipants.isEmpty ? "Přijmout výzvu" : "Přidat se")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(Theme.home.opacity(0.2), in: Capsule())
                }
                .buttonStyle(.plain)
                Button {
                    withAnimation { store.declineChallenge(challenge) }
                } label: {
                    Text("Teď ne")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }
}
