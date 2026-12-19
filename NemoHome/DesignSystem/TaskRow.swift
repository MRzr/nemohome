import SwiftUI
import NemoCore

/// One task occurrence with the same quick actions everywhere:
/// tap the circle = done, swipe right = done, swipe left = tomorrow / date / skip,
/// long press = edit, duplicate, note, delete.
struct TaskRow: View {
    @Environment(AppStore.self) private var store
    let occurrence: TaskOccurrence
    var showDate = false

    @State private var pickingDate = false
    @State private var editing = false
    @State private var addingNote = false
    @State private var noteText = ""
    @State private var confirmDelete = false

    private var task: TaskItem? { store.task(for: occurrence) }
    private var isDone: Bool { occurrence.status == .done }
    private var isSkipped: Bool { occurrence.status == .skipped }
    private var isOverdue: Bool { occurrence.isOverdue(today: store.today) }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            checkButton
            NavigationLink {
                TaskDetailView(taskID: occurrence.taskID)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.title(of: occurrence))
                        .strikethrough(isDone || isSkipped)
                        .foregroundStyle(isDone || isSkipped ? .secondary : .primary)
                    metadata
                }
            }
        }
        .padding(.vertical, 2)
        .swipeActions(edge: .leading) {
            if occurrence.isOpen {
                Button { store.complete(occurrence) } label: { Label("Splněno", systemImage: "checkmark") }
                    .tint(Theme.done)
            } else {
                Button { store.reopen(occurrence) } label: { Label("Vrátit", systemImage: "arrow.uturn.backward") }
                    .tint(.gray)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if occurrence.isOpen {
                Button { store.skip(occurrence) } label: { Label("Přeskočit", systemImage: "forward.end") }
                    .tint(Theme.skipped)
                Button { pickingDate = true } label: { Label("Datum", systemImage: "calendar") }
                    .tint(Theme.personal)
                Button { store.postponeToTomorrow(occurrence) } label: { Label("Zítra", systemImage: "sunrise") }
                    .tint(Theme.postponed)
            }
        }
        .contextMenu { menu }
        .sheet(isPresented: $pickingDate) {
            DatePickSheet(title: "Odložit na", initial: max(store.today, occurrence.effectiveDate).adding(days: 1)) {
                store.postpone(occurrence, to: $0)
            }
        }
        .sheet(isPresented: $editing) {
            if let task { TaskFormView(mode: .edit(task, occurrence: occurrence)) }
        }
        .alert("Poznámka ke splnění", isPresented: $addingNote) {
            TextField("Např. použit nový prostředek", text: $noteText)
            Button("Uložit") { store.setNote(noteText, on: occurrence) }
            Button("Zrušit", role: .cancel) {}
        }
        .confirmationDialog("Smazat úkol „\(task?.title ?? "")“?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Smazat (lze obnovit z Koše)", role: .destructive) { store.deleteTask(occurrence.taskID) }
        }
    }

    private var checkButton: some View {
        Button {
            if occurrence.isOpen { store.complete(occurrence) } else { store.reopen(occurrence) }
        } label: {
            Image(systemName: isDone ? "checkmark.circle.fill" : isSkipped ? "forward.end.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(isDone ? Theme.done : isSkipped ? Theme.skipped : (task.map { Theme.color(for: $0.kind) } ?? .secondary))
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(occurrence.isOpen ? "Označit jako splněné" : "Vrátit mezi otevřené")
    }

    @ViewBuilder private var metadata: some View {
        let chips = chipList
        if !chips.isEmpty || task?.assigneeID != nil {
            HStack(spacing: 6) {
                ForEach(chips.indices, id: \.self) { i in chips[i] }
                Spacer(minLength: 0)
                if let member = store.member(task?.assigneeID) {
                    MemberAvatar(member: member, size: 20)
                }
            }
        }
    }

    private var chipList: [Chip] {
        var chips: [Chip] = []
        if isOverdue {
            chips.append(Chip(text: CzechFormat.relative(occurrence.effectiveDate, today: store.today),
                              symbol: "exclamationmark.circle", color: Theme.overdue))
        } else if showDate {
            chips.append(Chip(text: CzechFormat.relative(occurrence.effectiveDate, today: store.today), symbol: "calendar"))
        }
        if let time = occurrence.overrideTime ?? task?.dueTime {
            chips.append(Chip(text: time.formatted, symbol: "clock"))
        }
        if let room = store.room(task?.roomID) {
            chips.append(Chip(text: room.name, symbol: room.symbolName, color: Color(hex: room.colorHex)))
        } else if let category = store.category(task?.categoryID) {
            chips.append(Chip(text: category.name, color: Color(hex: category.colorHex)))
        }
        if let priority = task?.priority, priority == .high {
            chips.append(Chip(text: "!", color: Theme.overdue))
        }
        if occurrence.wasPostponed && occurrence.isOpen {
            chips.append(Chip(text: "Odloženo", symbol: "arrow.turn.up.right", color: Theme.postponed))
        }
        if isSkipped {
            chips.append(Chip(text: "Přeskočeno", color: Theme.skipped))
        }
        if task?.isRecurring == true {
            chips.append(Chip(text: "", symbol: "repeat"))
        }
        return chips
    }

    @ViewBuilder private var menu: some View {
        if occurrence.isOpen {
            Button { store.complete(occurrence) } label: { Label("Splněno", systemImage: "checkmark") }
            Button { store.postponeToTomorrow(occurrence) } label: { Label("Odložit na zítra", systemImage: "sunrise") }
            Button { pickingDate = true } label: { Label("Odložit na datum…", systemImage: "calendar") }
            Button { store.skip(occurrence) } label: { Label("Přeskočit", systemImage: "forward.end") }
        } else {
            Button { store.reopen(occurrence) } label: { Label("Vrátit mezi otevřené", systemImage: "arrow.uturn.backward") }
            Button { noteText = occurrence.note; addingNote = true } label: { Label("Poznámka ke splnění", systemImage: "note.text") }
        }
        Divider()
        Button { editing = true } label: { Label("Upravit", systemImage: "pencil") }
        Button { store.duplicateTask(occurrence.taskID) } label: { Label("Duplikovat", systemImage: "plus.square.on.square") }
        Button(role: .destructive) { confirmDelete = true } label: { Label("Smazat", systemImage: "trash") }
    }
}

/// A habit on Today or in the Habits list: one tap marks it done.
struct HabitRow: View {
    @Environment(AppStore.self) private var store
    let habit: Habit
    var day: LocalDate? = nil

    var body: some View {
        let day = day ?? store.today
        let status = store.habitStatus(habit, on: day)
        let done = store.doneSlots(habit, on: day)
        let summary = store.habitSummary(habit)
        HStack(spacing: 12) {
            Button { store.toggleHabit(habit, on: day) } label: {
                ZStack {
                    Circle().fill(Color(hex: habit.colorHex).opacity(status == .done ? 1 : 0.15))
                    if habit.timesPerDay > 1 && status != .done {
                        ProgressRing(progress: Double(done) / Double(habit.timesPerDay), lineWidth: 3,
                                     color: Color(hex: habit.colorHex))
                            .padding(2)
                    }
                    Text(habit.emoji).font(.title3)
                }
                .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(status == .done ? "Zrušit splnění \(habit.name)" : "Splnit \(habit.name)")

            NavigationLink {
                HabitDetailView(habitID: habit.id)
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(habit.name)
                        .foregroundStyle(status == .skipped ? .secondary : .primary)
                    HStack(spacing: 6) {
                        if summary.currentStreak > 0 {
                            Chip(text: streakText(summary), symbol: "flame.fill", color: Theme.brand)
                        }
                        if habit.timesPerDay > 1 {
                            Chip(text: "\(done)/\(habit.timesPerDay)")
                        }
                        if status == .skipped { Chip(text: "Přeskočeno", color: Theme.skipped) }
                        if let quota = habit.recurrence.quota {
                            Chip(text: "\(quota.count)× \(quota.period == .week ? "týdně" : "měsíčně")")
                        }
                    }
                }
            }
        }
        .swipeActions(edge: .trailing) {
            Button { store.setHabit(habit, on: day, status: .skipped) } label: { Label("Přeskočit", systemImage: "forward.end") }
                .tint(Theme.skipped)
            Button { store.setHabit(habit, on: day, status: .missed) } label: { Label("Nesplněno", systemImage: "xmark") }
                .tint(Theme.overdue)
        }
        .swipeActions(edge: .leading) {
            Button { store.setHabit(habit, on: day, status: status == .done ? nil : .done) } label: {
                Label(status == .done ? "Zrušit" : "Splněno", systemImage: status == .done ? "arrow.uturn.backward" : "checkmark")
            }
            .tint(status == .done ? .gray : Theme.done)
        }
    }

    func streakText(_ s: HabitSummary) -> String {
        switch s.streakUnit {
        case .days: return Czech.count(s.currentStreak, "den", "dny", "dní")
        case .weeks: return Czech.count(s.currentStreak, "týden", "týdny", "týdnů")
        case .months: return Czech.count(s.currentStreak, "měsíc", "měsíce", "měsíců")
        }
    }
}
