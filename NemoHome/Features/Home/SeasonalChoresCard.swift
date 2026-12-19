import SwiftUI
import NemoCore

/// Once-a-year chores (window cleaning, tyres, gutters…) to add with one tap.
struct SeasonalChoresCard: View {
    @Environment(AppStore.self) private var store
    @State private var expanded = false

    var body: some View {
        let chores = store.availableSeasonalChores
        if !chores.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Sezónní úkoly", symbol: "leaf.arrow.triangle.circlepath", color: Theme.home)
                    Text("Jednou za rok, vždy ve stejném měsíci. Plus je přidá do domácnosti.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ForEach(expanded ? chores : Array(chores.prefix(4))) { chore in
                        HStack(spacing: 10) {
                            Image(systemName: chore.symbol)
                                .font(.body)
                                .foregroundStyle(Theme.home)
                                .frame(width: 34, height: 34)
                                .background(Theme.home.opacity(0.15), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(chore.title).font(.subheadline)
                                Text("Každý rok \(chore.czechMonth) · příště \(CzechFormat.shortDate(chore.nextDate(after: store.today)))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                withAnimation { store.addSeasonal(chore) }
                            } label: {
                                Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Theme.home)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Přidat \(chore.title)")
                        }
                    }
                    if chores.count > 4 {
                        Button(expanded ? "Méně" : "Ukázat všechny (\(chores.count))") {
                            withAnimation { expanded.toggle() }
                        }
                        .font(.subheadline)
                    }
                }
            }
        }
    }
}
