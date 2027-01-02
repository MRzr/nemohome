import SwiftUI
import NemoCore

/// "Narozeniny a výročí": everyone's birthdays, name days and anniversaries, soonest first.
/// A reminder comes a week ahead (with the gift idea) and on the day.
struct OccasionsView: View {
    @Environment(AppStore.self) private var store
    @State private var editing: Occasion?

    var body: some View {
        let list = Occasions.sorted(store.occasions, today: store.today)
        NemoList {
            if list.isEmpty {
                VStack(spacing: 6) {
                    Text("🎂").font(.system(size: 44))
                    Text("Zatím žádné narozeniny ani výročí").font(.headline)
                    Text("Přidej je a NEMO ti týden předem připomene dárek.")
                        .font(.subheadline).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .listRowBackground(Color.clear)
            }
            ForEach(list) { occasion in
                Button { editing = occasion } label: { OccasionRow(occasion: occasion) }
                    .buttonStyle(.plain)
                    .swipeActions {
                        Button(role: .destructive) { store.deleteOccasion(occasion) } label: {
                            Label("Smazat", systemImage: "trash")
                        }
                    }
                    .contextMenu {
                        if !occasion.giftIdea.isEmpty {
                            Button { store.addGiftToShopping(occasion) } label: {
                                Label("Dárek do nákupu", systemImage: "cart.badge.plus")
                            }
                        }
                        Button(role: .destructive) { store.deleteOccasion(occasion) } label: {
                            Label("Smazat", systemImage: "trash")
                        }
                    }
            }
        }
        .navigationTitle("Narozeniny a výročí")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    editing = Occasion(name: "", kind: .birthday, month: store.today.month, day: store.today.day)
                } label: { Image(systemName: "plus") }
                .accessibilityLabel("Přidat")
            }
        }
        .sheet(item: $editing) { OccasionForm(occasion: $0) }
    }
}

struct OccasionRow: View {
    @Environment(AppStore.self) private var store
    let occasion: Occasion

    var body: some View {
        let next = occasion.next(after: store.today)
        let left = store.today.days(until: next)
        HStack(spacing: 12) {
            Text(occasion.kind.emoji).font(.title2)
                .frame(width: 42, height: 42)
                .background(Theme.brand.opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(occasion.name).font(.headline)
                Text("\(occasion.kind.czech) · \(occasion.day). \(occasion.month)."
                     + (occasion.years(on: next).map { " · bude \($0)" } ?? ""))
                    .font(.caption).foregroundStyle(Theme.muted)
                if !occasion.giftIdea.isEmpty {
                    Text("🎁 \(occasion.giftIdea)").font(.caption).foregroundStyle(Theme.brand.readable)
                }
            }
            Spacer()
            Text(left == 0 ? "Dnes!" : Occasion.when(daysLeft: left).replacingOccurrences(of: "Za ", with: "za "))
                .font(.caption.weight(.semibold))
                .foregroundStyle(left <= 7 ? Theme.brand.readable : Theme.muted)
        }
        .contentShape(Rectangle())
    }
}

/// Add or change a birthday / name day / anniversary.
struct OccasionForm: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var occasion: Occasion
    @State private var knowsYear = false
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            NemoForm {
                Section {
                    Picker("Druh", selection: $occasion.kind) {
                        ForEach(Occasion.Kind.allCases, id: \.self) { Text("\($0.emoji) \($0.czech)").tag($0) }
                    }
                    TextField(occasion.kind == .anniversary ? "Čeho, např. Svatba" : "Kdo, např. Matěj",
                              text: $occasion.name, prompt: Theme.hint(occasion.kind == .anniversary ? "Čeho, např. Svatba" : "Kdo, např. Matěj"))
                        .font(.title3)
                }
                Section {
                    DatePicker("Datum", selection: $date, displayedComponents: .date)
                    Toggle("Znám rok (počítat věk / roky)", isOn: $knowsYear)
                }
                Section {
                    TextField("např. kniha, kytka, poukaz na masáž", text: $occasion.giftIdea, prompt: Theme.hint("např. kniha, kytka, poukaz na masáž"))
                } header: {
                    Text("Nápad na dárek").foregroundStyle(Theme.muted)
                } footer: {
                    Text("Týden předem přijde připomínka i s nápadem; dárek jde jedním klepnutím přidat do nákupu.").foregroundStyle(Theme.muted)
                }
            }
            .navigationTitle(store.occasions.contains { $0.id == occasion.id } ? "Upravit" : "Přidat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit") {
                        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
                        occasion.month = c.month ?? occasion.month
                        occasion.day = c.day ?? occasion.day
                        occasion.year = knowsYear ? c.year : nil
                        store.saveOccasion(occasion)
                        dismiss()
                    }
                    .disabled(occasion.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                knowsYear = occasion.year != nil
                let year = occasion.year ?? store.today.year
                date = LocalDate(year, occasion.month, min(occasion.day, LocalDate.daysInMonth(year: year, month: occasion.month)))
                    .at(hour: 12, minute: 0)
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// On Today when a birthday or anniversary is within a week.
struct OccasionsSoonCard: View {
    @Environment(AppStore.self) private var store
    let soon: [(occasion: Occasion, date: LocalDate, daysLeft: Int)]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(soon, id: \.occasion.id) { item in
                HStack(spacing: 10) {
                    Text(item.occasion.kind.emoji).font(.title2)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.occasion.sentence(when: Occasion.when(daysLeft: item.daysLeft), on: item.date))
                            .font(.subheadline.weight(.semibold))
                        if !item.occasion.giftIdea.isEmpty {
                            Text("🎁 \(item.occasion.giftIdea)").font(.caption).foregroundStyle(Theme.muted)
                        }
                    }
                    Spacer(minLength: 4)
                    if !item.occasion.giftIdea.isEmpty {
                        Button { store.addGiftToShopping(item.occasion) } label: {
                            Image(systemName: "cart.badge.plus")
                                .font(.subheadline.weight(.semibold))
                                .padding(8)
                                .background(Theme.brand.opacity(0.15), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Dárek do nákupu")
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }
}
