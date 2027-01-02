import SwiftUI
import NemoCore

/// Once-a-year chores (window cleaning, tyres, gutters…) to add with one tap.
struct SeasonalChoresCard: View {
    @Environment(AppStore.self) private var store
    @State private var expanded = false
    @State private var adding: SeasonalChore?

    var body: some View {
        let chores = store.availableSeasonalChores
        if !chores.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Sezónní úkoly", symbol: "leaf.arrow.triangle.circlepath", color: Theme.home)
                    Text("Jednou za rok, vždy ve stejném měsíci. Plus je přidá do domácnosti.")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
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
                                    .foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            Button {
                                adding = chore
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
            .sheet(item: $adding) { SeasonalChoreSheet(chore: $0) }
        }
    }
}

/// Before a seasonal chore is added: which room it belongs to and who takes care of it.
struct SeasonalChoreSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let chore: SeasonalChore
    @State private var roomID: UUID?
    @State private var assignees: Set<UUID> = []

    var body: some View {
        NavigationStack {
            NemoForm {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: chore.symbol)
                            .font(.title3)
                            .foregroundStyle(Theme.home)
                            .frame(width: 40, height: 40)
                            .background(Theme.home.opacity(0.15), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(chore.title).font(.headline)
                            Text("Každý rok \(chore.czechMonth) · příště \(CzechFormat.shortDate(chore.nextDate(after: store.today)))")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }
                NemoSection("Místnost") {
                    Picker("Místnost", selection: $roomID) {
                        Text("Bez místnosti").tag(UUID?.none)
                        ForEach(store.sortedRooms) { Label($0.name, systemImage: $0.symbolName).tag(UUID?.some($0.id)) }
                    }
                }
                Section {
                    row(text: "👥  Kdokoli", checked: assignees.isEmpty) { assignees.removeAll() }
                    ForEach(store.activeMembers) { member in
                        row(text: "\(member.avatarEmoji)  \(member.displayName)\(member.id == store.me.id ? " (ty)" : "")",
                            checked: assignees.contains(member.id)) {
                            if assignees.contains(member.id) { assignees.remove(member.id) } else { assignees.insert(member.id) }
                        }
                    }
                    if let fair = store.fairShareSuggestion, let member = store.member(fair.memberID) {
                        row(text: "⚖️  Spravedlivě: \(member.displayName)", checked: assignees == [member.id]) {
                            assignees = [member.id]
                        }
                    }
                } header: {
                    Text("Má na starosti").foregroundStyle(Theme.muted)
                } footer: {
                    Text("Můžeš vybrat i více lidí.").foregroundStyle(Theme.muted)
                }
            }
            .navigationTitle("Sezónní úkol")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Přidat") {
                        let ordered = store.members.map(\.id).filter { assignees.contains($0) }
                        withAnimation { store.addSeasonal(chore, roomID: roomID, assigneeIDs: ordered) }
                        dismiss()
                    }
                }
            }
            .onAppear { roomID = suggestedRoom }
        }
        .presentationDetents([.medium, .large])
    }

    /// Tyres go to the garage, plants to the garden… when such a room exists.
    private var suggestedRoom: UUID? {
        let wanted: String? = switch chore.symbol {
        case "car", "snowflake": "car"
        case "leaf", "cloud.rain": "leaf"
        case "tshirt": "tshirt"
        case "heater.vertical": "wrench.and.screwdriver"
        default: nil
        }
        guard let wanted else { return nil }
        return store.sortedRooms.first { $0.symbolName == wanted }?.id
    }

    private func row(text: String, checked: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(text).foregroundStyle(.primary)
                Spacer()
                if checked { Image(systemName: "checkmark").foregroundStyle(.tint) }
            }
        }
    }
}
