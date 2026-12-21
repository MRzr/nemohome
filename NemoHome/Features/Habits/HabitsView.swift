import SwiftUI
import NemoCore

/// All habits. Tap one to change it, + to add, drag to reorder, swipe to delete.
/// Checking habits off happens on the Today tab; streaks and charts live in Statistics.
struct HabitsView: View {
    @Environment(AppStore.self) private var store
    @State private var editing: Habit?
    @State private var adding = false
    @State private var deleting: Habit?
    @State private var isWide = false
    /// Inside the "Další" tab, which already has its navigation.
    var embedded = false

    var body: some View {
        let habits = store.activeHabits
        Group {
            Group {
                if isWide && !habits.isEmpty {
                    // Landscape: morning habits on the left, evening ones on the right.
                    HStack(alignment: .top, spacing: 24) {
                        List {
                            Section("Ráno") { rows(habits.filter { $0.timing != .evening }, movable: false) }
                        }
                        .contentMargins(.bottom, 90, for: .scrollContent)
                        .nemoListStyle(background: false)
                        List {
                            Section("Večer") { rows(habits.filter { $0.timing != .morning }, movable: false) }
                        }
                        .contentMargins(.bottom, 90, for: .scrollContent)
                        .nemoListStyle(background: false)
                    }
                    .background(SeaBackground())
                } else {
                    List {
                        if habits.isEmpty {
                            ContentUnavailableView {
                                Label("Zatím žádné návyky", systemImage: "leaf")
                            } description: {
                                Text("Přidej první návyk, třeba ranní protažení nebo čtení před spaním.")
                            } actions: {
                                Button("Přidat návyk") { adding = true }
                            }
                        }
                        rows(habits, movable: true)
                    }
                    .contentMargins(.bottom, 90, for: .scrollContent)
                    .nemoListStyle()
                }
            }
            .tracksWideLayout($isWide)
            .navigationTitle("Návyky")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { if !habits.isEmpty && !isWide { EditButton() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { adding = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Přidat návyk")
                }
            }
            .sheet(item: $editing) { HabitFormView(existing: $0) }
            .sheet(isPresented: $adding) { HabitFormView(existing: nil) }
            .confirmationDialog("Smazat návyk „\(deleting?.name ?? "")“ i s historií?",
                                isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                                titleVisibility: .visible) {
                Button("Smazat", role: .destructive) {
                    if let deleting { store.deleteHabit(deleting) }
                    deleting = nil
                }
            }
        }
        .inNavigationStack(!embedded)
    }
}

extension HabitsView {
    @ViewBuilder fileprivate func rows(_ habits: [Habit], movable: Bool) -> some View {
        let list = ForEach(habits) { habit in
            Button { editing = habit } label: { HabitListRow(habit: habit) }
                .buttonStyle(.plain)
                .swipeActions {
                    Button(role: .destructive) { deleting = habit } label: { Label("Smazat", systemImage: "trash") }
                }
        }
        if movable {
            list.onMove { store.moveHabits(habits, from: $0, to: $1) }
        } else {
            list
        }
    }
}

struct HabitListRow: View {
    let habit: Habit

    var body: some View {
        let color = Color(hex: habit.colorHex)
        HStack(spacing: 12) {
            HabitIcon(icon: habit.emoji, color: color)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.15), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(habit.name).foregroundStyle(.primary)
                HStack(spacing: 6) {
                    Text(habit.timing.czech)
                    Text("·")
                    Text(habit.recurrence.czechDescription)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if habit.isPausedNow { Chip(text: "Pozastaveno", symbol: "pause", color: Theme.skipped) }
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}
