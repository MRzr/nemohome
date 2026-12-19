import SwiftUI
import NemoCore

/// Long-press menu, date picker, edit sheet, note and delete confirmation for one occurrence.
/// Shared by the list row and the two-column tile, so every place offers the same actions.
struct TaskActions: ViewModifier {
    @Environment(AppStore.self) private var store
    let occurrence: TaskOccurrence
    @Binding var pickingDate: Bool

    @State private var editing = false
    @State private var addingNote = false
    @State private var noteText = ""
    @State private var confirmDelete = false

    private var task: TaskItem? { store.task(for: occurrence) }

    func body(content: Content) -> some View {
        content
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

/// The round check button: tap = done, tap again = back to open.
struct TaskCheckButton: View {
    @Environment(AppStore.self) private var store
    let occurrence: TaskOccurrence
    var font: Font = .title2

    var body: some View {
        let done = occurrence.status == .done
        let skipped = occurrence.status == .skipped
        Button {
            if occurrence.isOpen { store.complete(occurrence) } else { store.reopen(occurrence) }
        } label: {
            Image(systemName: done ? "checkmark.circle.fill" : skipped ? "forward.end.circle.fill" : "circle")
                .font(font)
                .foregroundStyle(done ? Theme.done : skipped ? Theme.skipped
                                 : (store.task(for: occurrence).map { Theme.color(for: $0.kind) } ?? .secondary))
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(occurrence.isOpen ? "Označit jako splněné" : "Vrátit mezi otevřené")
    }
}

/// Small labels under a task title (date, time, room, priority, postponed…).
struct TaskChips {
    @MainActor
    static func chips(for occurrence: TaskOccurrence, store: AppStore, showDate: Bool, compact: Bool = false) -> [Chip] {
        let task = store.task(for: occurrence)
        var chips: [Chip] = []
        if occurrence.isUndated && occurrence.isOpen {
            chips.append(Chip(text: "Bez termínu", symbol: "tray", color: .secondary))
        } else if occurrence.isOverdue(today: store.today) {
            chips.append(Chip(text: CzechFormat.relative(occurrence.effectiveDate, today: store.today),
                              symbol: "exclamationmark.circle", color: Theme.overdue))
        } else if showDate {
            chips.append(Chip(text: CzechFormat.relative(occurrence.effectiveDate, today: store.today), symbol: "calendar"))
        }
        if let time = occurrence.overrideTime ?? task?.dueTime {
            chips.append(Chip(text: time.formatted, symbol: "clock"))
        }
        if let room = store.room(task?.roomID) {
            chips.append(Chip(text: compact ? "" : room.name, symbol: room.symbolName, color: Color(hex: room.colorHex)))
        } else if let category = store.category(task?.categoryID), !compact {
            chips.append(Chip(text: category.name, color: Color(hex: category.colorHex)))
        }
        if task?.priority == .high {
            chips.append(Chip(text: "!", color: Theme.overdue))
        }
        if occurrence.wasPostponed && occurrence.isOpen {
            chips.append(Chip(text: compact ? "" : "Odloženo", symbol: "arrow.turn.up.right", color: Theme.postponed))
        }
        if occurrence.status == .skipped && !compact {
            chips.append(Chip(text: "Přeskočeno", color: Theme.skipped))
        }
        if task?.isRecurring == true && !compact {
            chips.append(Chip(text: "", symbol: "repeat"))
        }
        return chips
    }
}

/// Avatars of everyone responsible for a task.
struct AssigneeAvatars: View {
    @Environment(AppStore.self) private var store
    let task: TaskItem?
    var size: CGFloat = 20

    var body: some View {
        let members = (task?.assigneeIDs ?? []).compactMap { store.member($0) }
        HStack(spacing: -6) {
            ForEach(members) { MemberAvatar(member: $0, size: size) }
        }
    }
}

/// One task occurrence in a list: tap the circle = done, swipe right = done,
/// swipe left = tomorrow / date / skip, long press = edit, duplicate, note, delete.
struct TaskRow: View {
    @Environment(AppStore.self) private var store
    let occurrence: TaskOccurrence
    var showDate = false
    @State private var pickingDate = false

    var body: some View {
        let closed = !occurrence.isOpen
        let chips = TaskChips.chips(for: occurrence, store: store, showDate: showDate)
        let task = store.task(for: occurrence)
        HStack(alignment: .center, spacing: 12) {
            TaskCheckButton(occurrence: occurrence)
            NavigationLink {
                TaskDetailView(taskID: occurrence.taskID)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.title(of: occurrence))
                        .strikethrough(closed)
                        .foregroundStyle(closed ? .secondary : .primary)
                    if !chips.isEmpty || !(task?.assigneeIDs.isEmpty ?? true) {
                        HStack(spacing: 6) {
                            ForEach(chips.indices, id: \.self) { i in chips[i] }
                            Spacer(minLength: 0)
                            AssigneeAvatars(task: task)
                        }
                    }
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
        .modifier(TaskActions(occurrence: occurrence, pickingDate: $pickingDate))
    }
}

/// Compact card for the two-column Today grid. Long press offers all actions.
struct TaskTile: View {
    @Environment(AppStore.self) private var store
    let occurrence: TaskOccurrence
    var showDate = false
    @State private var pickingDate = false

    var body: some View {
        let closed = !occurrence.isOpen
        let task = store.task(for: occurrence)
        let chips = TaskChips.chips(for: occurrence, store: store, showDate: showDate, compact: true)
        NavigationLink {
            TaskDetailView(taskID: occurrence.taskID)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    TaskCheckButton(occurrence: occurrence, font: .title3)
                    Spacer(minLength: 0)
                    AssigneeAvatars(task: task, size: 20)
                }
                Text(store.title(of: occurrence))
                    .font(.subheadline.weight(.medium))
                    .strikethrough(closed)
                    .foregroundStyle(closed ? .secondary : .primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                if !chips.isEmpty {
                    HStack(spacing: 4) { ForEach(chips.indices, id: \.self) { i in chips[i] } }
                        .lineLimit(1)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .opacity(closed ? 0.7 : 1)
        }
        .buttonStyle(.plain)
        .modifier(TaskActions(occurrence: occurrence, pickingDate: $pickingDate))
    }
}

/// Compact habit card for the two-column Today grid.
struct HabitTile: View {
    @Environment(AppStore.self) private var store
    let habit: Habit

    var body: some View {
        let day = store.today
        let status = store.habitStatus(habit, on: day)
        let done = store.doneSlots(habit, on: day)
        let streak = store.habitSummary(habit).currentStreak
        let color = Color(hex: habit.colorHex)
        NavigationLink {
            HabitDetailView(habitID: habit.id)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Button { store.toggleHabit(habit) } label: {
                        ZStack {
                            Circle().fill(color.opacity(status == .done ? 1 : 0.15))
                            if habit.timesPerDay > 1 && status != .done {
                                ProgressRing(progress: Double(done) / Double(habit.timesPerDay), lineWidth: 3, color: color)
                                    .padding(2)
                            }
                            HabitIcon(icon: habit.emoji, color: status == .done ? .white : color)
                        }
                        .frame(width: 38, height: 38)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(status == .done ? "Zrušit splnění \(habit.name)" : "Splnit \(habit.name)")
                    Spacer(minLength: 0)
                    if streak > 0 {
                        Label("\(streak)", systemImage: "flame.fill").font(.caption.bold()).foregroundStyle(Theme.brand)
                    }
                }
                Text(habit.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(status == .skipped ? .secondary : .primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                if status == .skipped { Chip(text: "Přeskočeno", color: Theme.skipped) }
                else if let quota = habit.recurrence.quota {
                    Chip(text: "\(quota.count)× \(quota.period == .week ? "týdně" : "měsíčně")")
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
            .background(status == .done ? color.opacity(0.12) : Theme.card,
                        in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button { store.setHabit(habit, on: day, status: .done) } label: { Label("Splněno", systemImage: "checkmark") }
            Button { store.setHabit(habit, on: day, status: .skipped) } label: { Label("Přeskočit dnes", systemImage: "forward.end") }
            Button { store.setHabit(habit, on: day, status: .missed) } label: { Label("Nesplněno", systemImage: "xmark") }
            Button { store.setHabit(habit, on: day, status: nil) } label: { Label("Vymazat dnešní záznam", systemImage: "eraser") }
        }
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
                    HabitIcon(icon: habit.emoji, color: status == .done ? .white : Color(hex: habit.colorHex))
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
