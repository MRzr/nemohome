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
    @AppStorage(AppFeature.together.key) private var togetherOn = true
    @AppStorage(AppFeature.checkups.key) private var checkupsOn = true
    @State private var open: MoreDestination?

    /// Buttons + navigationDestination rather than NavigationLinks: those didn't react to taps here.
    enum MoreDestination: Hashable, Identifiable {
        case settings, habits, occasions, together, checkups, cards, statistics
        var id: Self { self }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { open = .settings } label: {
                        HStack(spacing: 12) {
                            MoreIcon(symbol: "gearshape.fill", color: .gray)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Nastavení").font(.headline)
                                Text("Profil, domácnost, upozornění, funkce")
                                    .font(.caption).foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            Chevron()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .cardRow(.single)
                }
                Section {
                    CardTitle(emoji: "🐚", title: "Funkce").cardRow(.title)
                    Group {
                        Button { open = .habits } label: {
                            MoreRow(title: "Návyky", symbol: "leaf.fill", color: Theme.habit,
                                    detail: store.activeHabits.isEmpty ? nil : "\(store.activeHabits.count)")
                        }
                        if occasionsOn {
                            Button { open = .occasions } label: {
                                MoreRow(title: "Narozeniny a výročí", symbol: "gift.fill", color: .pink,
                                        detail: store.occasions.isEmpty ? nil : "\(store.occasions.count)")
                            }
                        }
                        if togetherOn {
                            Button { open = .together } label: {
                                MoreRow(title: "Dny spolu", symbol: "heart.fill", color: .red, detail: togetherDetail)
                            }
                        }
                        if checkupsOn {
                            Button { open = .checkups } label: {
                                MoreRow(title: "Preventivní prohlídky", symbol: "stethoscope", color: .red,
                                        detail: checkupsDetail)
                            }
                        }
                        // Without the shopping list the cards have a tab of their own.
                        if cardsOn && shoppingOn {
                            Button { open = .cards } label: {
                                MoreRow(title: "Věrnostní karty", symbol: "wallet.pass.fill", color: Theme.personal, detail: nil)
                            }
                        }
                        // With goals on, statistics are a page in Cíle.
                        if !goalsOn {
                            Button { open = .statistics } label: {
                                MoreRow(title: "Statistiky", symbol: "chart.bar.fill", color: Theme.home, detail: nil)
                            }
                        }
                    }
                    .cardRow(.row)
                    CardBottom()
                }
            }
            .contentMargins(.top, 4, for: .scrollContent)
            .contentMargins(.bottom, 90, for: .scrollContent)
            .nemoListStyle(rowHeight: 8)
            .listSectionSpacing(14)
            .buttonStyle(.plain)
            .drivesSceneHeader()
            .sceneHeader("Další")
            .navigationDestination(item: $open) { destination in
                switch destination {
                case .settings: SettingsView(embedded: true)
                case .habits: HabitsView(embedded: true)
                case .occasions: OccasionsView()
                case .together: TogetherView()
                case .checkups: CheckupsView()
                case .cards:
                    ScrollView { LoyaltyCardsSection(inSheet: true).padding().padding(.bottom, 90) }
                        .background(SeaBackground())
                        .navigationTitle("Věrnostní karty")
                case .statistics: StatisticsContent().navigationTitle("Statistiky")
                }
            }
        }
    }

    /// "3 245 dní" from the first date set.
    private var togetherDetail: String? {
        store.togetherDates.first.map { "\(CzechFormat.number($0.days(on: store.today))) \($0.dayWord(on: store.today))" }
    }

    /// "🔴 1" when something is overdue, "🟠 2" when coming within a month, else how many there are.
    private var checkupsDetail: String? {
        let statuses = store.checkups.map { $0.status(today: store.today) }
        let overdue = statuses.filter { $0 == .overdue }.count
        let soon = statuses.filter { $0 == .soon }.count
        if overdue > 0 { return "🔴 \(overdue)" }
        if soon > 0 { return "🟠 \(soon)" }
        return statuses.isEmpty ? nil : "\(statuses.count)"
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
            if let detail { Text(detail).foregroundStyle(Theme.muted) }
            Chevron()
        }
        .frame(minHeight: Theme.rowHeight)
        .contentShape(Rectangle())
    }
}

private struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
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
