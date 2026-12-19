import SwiftUI
import NemoCore

struct HabitsView: View {
    @Environment(AppStore.self) private var store
    @State private var adding = false
    @State private var categoryFilter: UUID?

    var body: some View {
        let all = store.activeHabits.filter { categoryFilter == nil || $0.categoryID == categoryFilter }
        let running = all.filter { !$0.isPausedNow }
        let paused = all.filter(\.isPausedNow)
        let habitCategories = store.categories.filter { $0.scope == .habit }

        NavigationStack {
            List {
                if !habitCategories.isEmpty {
                    Section {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                filterChip("Vše", selected: categoryFilter == nil) { categoryFilter = nil }
                                ForEach(habitCategories) { c in
                                    filterChip(c.name, color: Color(hex: c.colorHex), selected: categoryFilter == c.id) {
                                        categoryFilter = categoryFilter == c.id ? nil : c.id
                                    }
                                }
                            }
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Section {
                    if running.isEmpty {
                        ContentUnavailableView("Zatím žádné návyky", systemImage: "flame",
                                               description: Text("Přidej první návyk tlačítkem +"))
                    }
                    ForEach(running) { habit in
                        VStack(alignment: .leading, spacing: 8) {
                            HabitRow(habit: habit)
                            weekStrip(habit)
                        }
                    }
                    .onMove { store.moveHabits(running, from: $0, to: $1) }
                } header: {
                    Text("Aktivní")
                }

                if !paused.isEmpty {
                    Section("Pozastavené") {
                        ForEach(paused) { habit in
                            NavigationLink {
                                HabitDetailView(habitID: habit.id)
                            } label: {
                                Label {
                                    Text(habit.name).foregroundStyle(.secondary)
                                } icon: {
                                    Text(habit.emoji)
                                }
                            }
                        }
                    }
                }
            }
            .contentMargins(.bottom, 90, for: .scrollContent)
            .navigationTitle("Návyky")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { EditButton() }
            }
        }
    }

    /// Last 7 days as small dots, today on the right.
    private func weekStrip(_ habit: Habit) -> some View {
        let days = store.today.adding(days: -6).through(store.today)
        return HStack(spacing: 6) {
            ForEach(days, id: \.self) { day in
                VStack(spacing: 3) {
                    Text(day.weekday.shortCzech).font(.caption2).foregroundStyle(.secondary)
                    Circle()
                        .fill(dotColor(store.habitStatus(habit, on: day), habit: habit))
                        .frame(width: 12, height: 12)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.leading, 52)
        .accessibilityHidden(true)
    }

    private func dotColor(_ status: HabitDayStatus, habit: Habit) -> Color {
        switch status {
        case .done: return Color(hex: habit.colorHex)
        case .partial: return Color(hex: habit.colorHex).opacity(0.5)
        case .skipped: return Theme.skipped.opacity(0.5)
        case .missed: return Theme.overdue.opacity(0.4)
        case .pending: return Color(hex: habit.colorHex).opacity(0.15)
        case .paused, .notScheduled: return Theme.subtle
        }
    }

    private func filterChip(_ title: String, color: Color = Theme.brand, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(selected ? color.opacity(0.2) : Theme.card, in: Capsule())
                .overlay(Capsule().stroke(selected ? color : .clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct HabitDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let habitID: UUID
    @State private var editing = false
    @State private var confirmDelete = false

    var body: some View {
        if let habit = store.planner.habits.first(where: { $0.id == habitID }) {
            content(habit)
        } else {
            ContentUnavailableView("Návyk byl smazán", systemImage: "trash")
        }
    }

    private func content(_ habit: Habit) -> some View {
        let summary = store.habitSummary(habit)
        let unit: String = switch summary.streakUnit {
        case .days: Czech.plural(summary.currentStreak, "den", "dny", "dní")
        case .weeks: Czech.plural(summary.currentStreak, "týden", "týdny", "týdnů")
        case .months: Czech.plural(summary.currentStreak, "měsíc", "měsíce", "měsíců")
        }
        // 12 full weeks ending this week, Monday first.
        let gridStart = store.today.startOfWeek.adding(days: -7 * 11)
        let gridDays = gridStart.through(store.today.startOfWeek.adding(days: 6))
        let history = store.planner.completions(of: habit.id).sorted { $0.recordedAt > $1.recordedAt }.prefix(30)

        return List {
            Section {
                HStack(spacing: 14) {
                    Text(habit.emoji).font(.system(size: 44))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(habit.name).font(.title2.bold())
                        Text(habit.recurrence.czechDescription).foregroundStyle(.secondary)
                        if !habit.details.isEmpty { Text(habit.details).font(.subheadline) }
                        if !habit.goal.isEmpty { Chip(text: "Cíl: \(habit.goal)", symbol: "target", color: Color(hex: habit.colorHex)) }
                    }
                }
                .padding(.vertical, 4)
                if habit.isPausedNow {
                    Label("Pozastaveno – historie zůstává zachována", systemImage: "pause.circle")
                        .foregroundStyle(Theme.postponed)
                }
            }

            Section {
                Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                    GridRow {
                        stat("Aktuální streak", "\(summary.currentStreak) \(unit)", symbol: "flame.fill", color: Theme.brand)
                        stat("Nejdelší streak", "\(summary.longestStreak)", symbol: "trophy.fill", color: Theme.postponed)
                    }
                    GridRow {
                        stat("Posledních 7 dní", CzechFormat.percent(summary.rate7), symbol: "7.circle", color: Theme.habit)
                        stat("Posledních 30 dní", CzechFormat.percent(summary.rate30), symbol: "30.circle", color: Theme.personal)
                    }
                    GridRow {
                        stat("Splněno celkem", "\(summary.totalDone)×", symbol: "checkmark.seal.fill", color: Theme.done)
                            .gridCellColumns(2)
                    }
                }
                .padding(.vertical, 6)
            }

            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 4) {
                        ForEach(Weekday.allCases, id: \.self) { w in
                            Text(w.shortCzech).font(.caption2).foregroundStyle(.secondary).frame(width: 14)
                        }
                    }
                    HabitHeatmap(habit: habit, days: gridDays, status: { store.habitStatus(habit, on: $0) })
                    StatusLegend(items: [("Splněno", Color(hex: habit.colorHex)), ("Přeskočeno", Theme.skipped),
                                         ("Nesplněno", Theme.overdue), ("Pauza", Theme.subtle)])
                }
                .padding(.vertical, 6)
            } header: {
                Text("Posledních 12 týdnů")
            }

            Section {
                ForEach(Array(store.today.adding(days: -6).through(store.today).reversed()), id: \.self) { day in
                    let status = store.habitStatus(habit, on: day)
                    if status != .notScheduled {
                        Menu {
                            Button { store.setHabit(habit, on: day, status: .done) } label: { Label("Splněno", systemImage: "checkmark") }
                            Button { store.setHabit(habit, on: day, status: .skipped) } label: { Label("Přeskočeno", systemImage: "forward.end") }
                            Button { store.setHabit(habit, on: day, status: .missed) } label: { Label("Nesplněno", systemImage: "xmark") }
                            Button(role: .destructive) { store.setHabit(habit, on: day, status: nil) } label: { Label("Vymazat záznam", systemImage: "eraser") }
                        } label: {
                            HStack {
                                Text(CzechFormat.relative(day, today: store.today)).foregroundStyle(.primary)
                                Spacer()
                                statusBadge(status)
                            }
                        }
                    }
                }
            } header: {
                Text("Zapsat zpětně")
            } footer: {
                Text("Přeskočený den streak nepřeruší, ale ani nepřičte. Den bez záznamu se počítá jako nesplněný.")
            }

            if !history.isEmpty {
                Section("Poznámky a historie") {
                    ForEach(Array(history)) { c in
                        HStack {
                            Text(CzechFormat.shortDate(c.date))
                            if habit.timesPerDay > 1 { Text(c.slot == 0 ? "ráno" : "večer").foregroundStyle(.secondary) }
                            Spacer()
                            if !c.note.isEmpty { Text(c.note).foregroundStyle(.secondary).lineLimit(1) }
                            statusBadge(c.status == .done ? .done : c.status == .skipped ? .skipped : .missed)
                        }
                        .font(.subheadline)
                    }
                }
            }

            Section {
                if habit.isPausedNow {
                    Button { store.resumeHabit(habit) } label: { Label("Obnovit návyk", systemImage: "play.circle") }
                } else {
                    Button { store.pauseHabit(habit) } label: { Label("Pozastavit", systemImage: "pause.circle") }
                }
                Button(role: .destructive) { confirmDelete = true } label: { Label("Smazat návyk", systemImage: "trash") }
            }
        }
        .navigationTitle(habit.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Upravit") { editing = true }
        }
        .sheet(isPresented: $editing) { HabitFormView(existing: habit) }
        .confirmationDialog("Smazat návyk i s celou historií?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Smazat", role: .destructive) {
                store.deleteHabit(habit)
                dismiss()
            }
            Button("Raději pozastavit") { store.pauseHabit(habit) }
        }
    }

    private func stat(_ title: String, _ value: String, symbol: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol).font(.caption).foregroundStyle(color)
            Text(value).font(.title3.bold().monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
    }

    private func statusBadge(_ status: HabitDayStatus) -> some View {
        switch status {
        case .done: return Chip(text: "Splněno", symbol: "checkmark", color: Theme.done)
        case .partial: return Chip(text: "Částečně", color: Theme.postponed)
        case .skipped: return Chip(text: "Přeskočeno", color: Theme.skipped)
        case .missed: return Chip(text: "Nesplněno", color: Theme.overdue)
        case .paused: return Chip(text: "Pauza", color: .secondary)
        case .pending: return Chip(text: "Čeká", color: Theme.personal)
        case .notScheduled: return Chip(text: "–", color: .secondary)
        }
    }
}
