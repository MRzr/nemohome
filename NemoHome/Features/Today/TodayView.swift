import SwiftUI
import NemoCore

struct TodayView: View {
    @Environment(AppStore.self) private var store
    @State private var showSettings = false
    @State private var showSearch = false
    @State private var showUpcoming = false
    @State private var showDone = true

    var body: some View {
        let summary = store.summary
        let overdue = store.overdue
        let habits = store.habits(on: store.today)
        let personal = store.todayOccurrences(.reminder)
        let home = store.todayOccurrences(.home)
        let upcoming = store.upcoming()

        NavigationStack {
            List {
                Section {
                    header(summary)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 4, trailing: 4))

                if !overdue.isEmpty {
                    Section {
                        ForEach(overdue) { TaskRow(occurrence: $0) }
                    } header: {
                        SectionHeader(title: "Po termínu", symbol: "exclamationmark.triangle.fill", color: Theme.overdue,
                                      trailing: "\(overdue.count)")
                    }
                }

                Section {
                    if habits.isEmpty {
                        EmptyHint(text: "Dnes žádné návyky", symbol: "leaf")
                    }
                    ForEach(habits) { HabitRow(habit: $0) }
                } header: {
                    SectionHeader(title: "Osobní návyky", symbol: "flame.fill", color: Theme.habit,
                                  trailing: "\(summary.habitsDone)/\(summary.habitsTotal)")
                }

                Section {
                    let visible = showDone ? personal : personal.filter(\.isOpen)
                    if visible.isEmpty { EmptyHint(text: "Žádné osobní úkoly na dnešek") }
                    ForEach(visible) { TaskRow(occurrence: $0) }
                } header: {
                    SectionHeader(title: "Osobní úkoly", symbol: "checklist", color: Theme.personal,
                                  trailing: "\(summary.remindersDone)/\(summary.remindersTotal)")
                }

                Section {
                    let visible = showDone ? home : home.filter(\.isOpen)
                    if visible.isEmpty { EmptyHint(text: "Doma je dnes hotovo", symbol: "house") }
                    ForEach(visible) { TaskRow(occurrence: $0) }
                } header: {
                    SectionHeader(title: "Domácnost", symbol: "house.fill", color: Theme.home,
                                  trailing: "\(home.filter { $0.status == .done }.count)/\(home.count)")
                }

                Section {
                    DisclosureGroup(isExpanded: $showUpcoming) {
                        if upcoming.isEmpty { EmptyHint(text: "Příštích 7 dní je volno", symbol: "sun.max") }
                        ForEach(upcoming) { TaskRow(occurrence: $0, showDate: true) }
                    } label: {
                        SectionHeader(title: "Nadcházející", symbol: "calendar", color: .secondary,
                                      trailing: "\(upcoming.count)")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(14)
            .contentMargins(.bottom, 90, for: .scrollContent)
            .navigationTitle("Dnes")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSearch = true } label: { Image(systemName: "magnifyingglass") }
                        .accessibilityLabel("Hledat")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { withAnimation { showDone.toggle() } } label: {
                        Image(systemName: showDone ? "eye" : "eye.slash")
                    }
                    .accessibilityLabel(showDone ? "Skrýt splněné" : "Zobrazit splněné")
                    Button { showSettings = true } label: {
                        MemberAvatar(member: store.me, size: 30)
                    }
                    .accessibilityLabel("Nastavení")
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showSearch) { SearchView() }
        }
    }

    private func header(_ summary: DailySummary) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(CzechFormat.weekdayAndDate(store.today))
                    .font(.title3.weight(.semibold))
                Text(greeting(summary))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Chip(text: "Hotovo \(summary.done)", symbol: "checkmark", color: Theme.done)
                    Chip(text: "Zbývá \(summary.remaining)", symbol: "circle.dashed", color: Theme.personal)
                    if summary.overdue > 0 {
                        Chip(text: "Po termínu \(summary.overdue)", color: Theme.overdue)
                    }
                }
            }
            Spacer(minLength: 0)
            ZStack {
                ProgressRing(progress: summary.progress, lineWidth: 9)
                Text("\(Int((summary.progress * 100).rounded())) %")
                    .font(.headline.monospacedDigit())
                    .contentTransition(.numericText())
            }
            .frame(width: 76, height: 76)
        }
        .padding(Theme.padding)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }

    private func greeting(_ summary: DailySummary) -> String {
        if summary.total == 0 { return "Dnes nic naplánovaného. Užij si den." }
        if summary.remaining == 0 { return "Všechno hotovo. Skvělá práce! 🎉" }
        return "Čeká tě ještě " + Czech.count(summary.remaining, "úkol", "úkoly", "úkolů") + "."
    }
}

/// Finds tasks across reminders and household chores.
struct SearchView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                let results = store.search(query)
                if !query.isEmpty && results.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
                ForEach(results) { task in
                    NavigationLink {
                        TaskDetailView(taskID: task.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(task.title)
                            HStack(spacing: 6) {
                                if let room = store.room(task.roomID) {
                                    Chip(text: room.name, symbol: room.symbolName, color: Color(hex: room.colorHex))
                                }
                                if let last = store.planner.lastCompletion(of: task.id) {
                                    Chip(text: "Naposledy " + CzechFormat.ago(last.effectiveDate, today: store.today))
                                }
                                if let next = store.planner.nextOpenOccurrence(of: task.id) {
                                    Chip(text: CzechFormat.relative(next.effectiveDate, today: store.today), symbol: "calendar")
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Např. pračka")
            .navigationTitle("Hledat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { dismiss() } }
            }
        }
    }
}
