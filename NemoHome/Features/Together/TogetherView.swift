import SwiftUI
import NemoCore

/// "Dny spolu": how many days since the relationship started and since the wedding.
/// The dates are shared with the household; the widget "Dny spolu" shows the same numbers.
struct TogetherView: View {
    @Environment(AppStore.self) private var store
    @State private var editing: TogetherDate.Kind?

    var body: some View {
        NemoList {
            if store.togetherDates.isEmpty {
                VStack(spacing: 6) {
                    Text("❤️").font(.system(size: 44))
                    Text("Kolik dní jste spolu?").font(.headline)
                    Text("Zadej začátek vztahu, svatbu, nebo obojí.")
                        .font(.subheadline).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .listRowBackground(Color.clear)
            }
            ForEach(store.togetherDates) { item in
                Section { TogetherCard(item: item, names: store.coupleNames, today: store.today) }
            }
            Section {
                ForEach(TogetherDate.Kind.allCases, id: \.self) { kind in
                    let item = store.togetherDates.first(kind)
                    Button { editing = kind } label: {
                        HStack {
                            Text("\(kind.emoji) \(kind.czech)")
                            Spacer()
                            Text(item.map { AppStore.czechDate($0.date) } ?? "Přidat datum")
                                .foregroundStyle(item == nil ? Theme.brand.readable : Theme.muted)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .swipeActions {
                        if item != nil {
                            Button(role: .destructive) { store.setTogetherDate(nil, for: kind) } label: {
                                Label("Smazat", systemImage: "trash")
                            }
                        }
                    }
                }
            } header: {
                Text("Počítat od").foregroundStyle(Theme.muted)
            } footer: {
                Text("Data vidí celá domácnost. Na plochu nebo zamčenou obrazovku si můžeš přidat widget NEMO „Dny spolu“.").foregroundStyle(Theme.muted)
            }
        }
        .navigationTitle("Dny spolu")
        .sheet(item: $editing) { kind in
            TogetherDateForm(kind: kind, current: store.togetherDates.first(kind)?.date)
        }
    }
}

private struct TogetherCard: View {
    let item: TogetherDate
    let names: String?
    let today: LocalDate

    var body: some View {
        let anniversary = item.nextAnniversary(after: today)
        let round = item.nextRoundDays(after: today)
        VStack(spacing: 4) {
            if let names { Text(names).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.muted) }
            Text(CzechFormat.number(item.days(on: today)))
                .font(.system(size: 60, weight: .bold, design: .rounded))
                .foregroundStyle(.pink)
                .lineLimit(1).minimumScaleFactor(0.5)
            Text("\(item.dayWord(on: today)) \(item.kind.counted) \(item.kind.emoji)").font(.headline)
            Text(item.elapsedText(on: today)).font(.subheadline).foregroundStyle(Theme.muted)
            Divider().padding(.vertical, 8)
            upcoming(Czech.count(anniversary.years, "rok", "roky", "let"), on: anniversary.date)
            upcoming("\(CzechFormat.number(round.days)) dní", on: round.date)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private func upcoming(_ what: String, on date: LocalDate) -> some View {
        HStack {
            Text(what).fontWeight(.medium)
            Spacer()
            Text("\(AppStore.czechDate(date)) · \(Occasion.when(daysLeft: today.days(until: date)).lowercased())")
                .foregroundStyle(Theme.muted)
        }
        .font(.subheadline)
    }
}

private struct TogetherDateForm: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let kind: TogetherDate.Kind
    let isNew: Bool
    @State private var date: Date

    init(kind: TogetherDate.Kind, current: LocalDate?) {
        self.kind = kind
        isNew = current == nil
        _date = State(initialValue: current?.at(hour: 12, minute: 0) ?? Date())
    }

    var body: some View {
        NavigationStack {
            NemoForm {
                // Wheels: the year is often many years back.
                DatePicker(kind.czech, selection: $date, in: ...Date(), displayedComponents: .date)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .environment(\.locale, CzechFormat.locale)
                    .frame(maxWidth: .infinity)
                if !isNew {
                    Button("Smazat datum", role: .destructive) {
                        store.setTogetherDate(nil, for: kind)
                        dismiss()
                    }
                }
            }
            .navigationTitle("\(kind.emoji) \(kind.czech)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit") {
                        store.setTogetherDate(LocalDate(date: date), for: kind)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
