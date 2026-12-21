import SwiftUI
import NemoCore

/// The "Další" tab: Settings at the top, then the features that don't have a tab of their own
/// (Návyky first; more will come here over time).
struct MoreView: View {
    @Environment(AppStore.self) private var store
    @AppStorage(AppFeature.shopping.key) private var shoppingOn = true
    @AppStorage(AppFeature.loyaltyCards.key) private var cardsOn = true
    @AppStorage(AppFeature.goals.key) private var goalsOn = true
    @AppStorage(AppFeature.occasions.key) private var occasionsOn = true

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { SettingsView(embedded: true) } label: {
                        HStack(spacing: 12) {
                            MoreIcon(symbol: "gearshape.fill", color: .gray)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Nastavení").font(.headline)
                                Text("Profil, domácnost, upozornění, funkce")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("Funkce") {
                    NavigationLink { HabitsView(embedded: true) } label: {
                        MoreRow(title: "Návyky", symbol: "leaf.fill", color: Theme.habit,
                                detail: store.activeHabits.isEmpty ? nil : "\(store.activeHabits.count)")
                    }
                    if occasionsOn {
                        NavigationLink { OccasionsView() } label: {
                            MoreRow(title: "Narozeniny a výročí", symbol: "gift.fill", color: .pink,
                                    detail: store.occasions.isEmpty ? nil : "\(store.occasions.count)")
                        }
                    }
                    // Without the shopping list the cards have a tab of their own.
                    if cardsOn && shoppingOn {
                        NavigationLink {
                            ScrollView { LoyaltyCardsSection(inSheet: true).padding().padding(.bottom, 90) }
                                .background(SeaBackground())
                                .navigationTitle("Věrnostní karty")
                        } label: {
                            MoreRow(title: "Věrnostní karty", symbol: "wallet.pass.fill", color: Theme.personal, detail: nil)
                        }
                    }
                    // With goals on, statistics are a page in Cíle.
                    if !goalsOn {
                        NavigationLink {
                            StatisticsContent().navigationTitle("Statistiky")
                        } label: {
                            MoreRow(title: "Statistiky", symbol: "chart.bar.fill", color: Theme.home, detail: nil)
                        }
                    }
                }
            }
            .nemoListStyle()
            .navigationTitle("Další")
        }
    }
}

private struct MoreRow: View {
    let title: String
    let symbol: String
    let color: Color
    let detail: String?

    var body: some View {
        HStack(spacing: 12) {
            MoreIcon(symbol: symbol, color: color)
            Text(title)
            Spacer()
            if let detail { Text(detail).foregroundStyle(.secondary) }
        }
    }
}

/// A Settings-style rounded square with a white SF Symbol.
private struct MoreIcon: View {
    let symbol: String
    let color: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

extension View {
    /// Wraps the view in its own NavigationStack unless it is pushed inside another one.
    @ViewBuilder func inNavigationStack(_ wrap: Bool) -> some View {
        if wrap { NavigationStack { self } } else { self }
    }
}
