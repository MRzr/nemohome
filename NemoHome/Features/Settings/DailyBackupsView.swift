import SwiftUI
import NemoCore

/// Nastavení › Data › Automatické zálohy: the household as it was on each of the last 14 days
/// (saved once a day on this iPhone). Restoring replaces everything, for the whole household.
struct DailyBackupsView: View {
    @Environment(AppStore.self) private var store
    @State private var days: [LocalDate] = []
    @State private var chosen: LocalDate?
    @State private var loaded: NemoBackup?
    @State private var error: String?

    var body: some View {
        NemoList {
            if !AppFeature.autoBackup.isOn {
                Section {
                    Text("Automatická záloha je vypnutá v Nastavení › Funkce. Starší zálohy zůstávají níže.")
                        .foregroundStyle(Theme.muted)
                }
            }
            Section {
                if days.isEmpty {
                    Text("Zatím tu žádná záloha není. První se uloží dnes při otevření aplikace.")
                        .foregroundStyle(Theme.muted)
                }
                ForEach(days, id: \.self) { day in
                    Button { choose(day) } label: {
                        HStack {
                            Label(title(for: day), systemImage: "calendar")
                            Spacer()
                            Image(systemName: "arrow.uturn.backward").foregroundStyle(Theme.muted)
                        }
                    }
                    .tint(.primary)
                }
            } footer: {
                Text("Každý den se jednou uloží celá domácnost (úkoly, návyky, nákup, cíle…) do tohoto iPhonu. Zálohy se drží 14 dní a neposílají se do iCloudu.").foregroundStyle(Theme.muted)
            }
        }
        .navigationTitle("Automatické zálohy")
        .onAppear {
            store.saveDailyBackup()
            days = DailyBackups.standard.days()
        }
        .confirmationDialog(chosen.map { "Vrátit domácnost do stavu – \(title(for: $0).lowercased())?" } ?? "",
                            isPresented: Binding(get: { loaded != nil }, set: { if !$0 { loaded = nil; chosen = nil } }),
                            titleVisibility: .visible) {
            Button("Obnovit zálohu", role: .destructive) {
                if let loaded { store.restore(from: loaded) }
                loaded = nil
                chosen = nil
            }
        } message: {
            Text(summary)
        }
        .alert("Zálohu nejde načíst", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(error ?? "")
        }
    }

    private func choose(_ day: LocalDate) {
        do {
            loaded = try DailyBackups.standard.load(day)
            chosen = day
        } catch {
            self.error = error.localizedDescription
        }
    }

    private var summary: String {
        guard let state = loaded?.state else { return "" }
        let tasks = state.planner.tasks.filter { !$0.isDeleted }.count
        let habits = state.planner.habits.count
        return "Záloha obsahuje \(Czech.count(tasks, "úkol", "úkoly", "úkolů")) a \(Czech.count(habits, "návyk", "návyky", "návyků")). Všechno, co je teď v aplikaci, se nahradí stavem z toho dne – u obou členů domácnosti."
    }

    private func title(for day: LocalDate) -> String {
        if day == store.today { return "Dnes" }
        if day == store.today.adding(days: -1) { return "Včera" }
        let date = Calendar.current.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? Date()
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "cs_CZ")))
    }
}
