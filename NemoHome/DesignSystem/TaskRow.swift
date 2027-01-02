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
    var font: Font = .title3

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
                .sparkleBurst(when: done)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(occurrence.isOpen ? "Označit jako splněné" : "Vrátit mezi otevřené")
    }
}

/// Small labels under a task title (date, time, room, priority, postponed…).
struct TaskChips {
    @MainActor
    static func chips(for occurrence: TaskOccurrence, store: AppStore, showDate: Bool, compact: Bool = false,
                      showRoom: Bool = true) -> [Chip] {
        let task = store.task(for: occurrence)
        var chips: [Chip] = []
        if occurrence.isUndated {
            // Reminders have no date: nothing to show.
        } else if occurrence.isOverdue(today: store.today) {
            // Left undone earlier, so it moved to today by itself.
            chips.append(Chip(text: "Přesunuto · " + CzechFormat.ago(occurrence.effectiveDate, today: store.today),
                              symbol: "arrow.turn.up.right", color: Theme.postponed))
        } else if showDate {
            chips.append(Chip(text: CzechFormat.relative(occurrence.effectiveDate, today: store.today), symbol: "calendar"))
        }
        if let time = occurrence.overrideTime ?? task?.dueTime {
            chips.append(Chip(text: time.formatted, symbol: "clock"))
        }
        if let room = store.room(task?.roomID) {
            if showRoom {
                chips.append(Chip(text: compact ? "" : room.name, symbol: room.symbolName, color: Color(hex: room.colorHex)))
            }
        } else if let category = store.category(task?.categoryID), !compact {
            chips.append(Chip(text: category.name, color: Color(hex: category.colorHex)))
        }
        if occurrence.wasPostponed && occurrence.isOpen {
            chips.append(Chip(text: compact ? "" : "Odloženo", symbol: "arrow.turn.up.right", color: Theme.postponed))
        }
        if occurrence.status == .skipped && !compact {
            chips.append(Chip(text: "Přeskočeno", color: Theme.skipped))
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
        // Overlapping, each on a solid disc with a light ring, so two people read as two.
        HStack(spacing: -size * 0.35) {
            ForEach(Array(members.enumerated()), id: \.element.id) { index, member in
                MemberAvatar(member: member, size: size)
                    .background(Circle().fill(Theme.card))
                    .overlay(Circle().stroke(Theme.card, lineWidth: 1.5).padding(-1.5))
                    .zIndex(Double(members.count - index))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(members.map(\.displayName).joined(separator: " a "))
    }
}

/// One task occurrence in a list: circle on the left = done, then its icon and name.
/// Swipe right = done, swipe left = skip / tomorrow, long press = more.
struct TaskRow: View {
    @Environment(AppStore.self) private var store
    let occurrence: TaskOccurrence
    var showDate = false
    var showRoom = true
    var showIcon = true
    @State private var pickingDate = false

    var body: some View {
        let closed = !occurrence.isOpen
        let chips = TaskChips.chips(for: occurrence, store: store, showDate: showDate, showRoom: showRoom && !showIcon)
        let task = store.task(for: occurrence)
        HStack(alignment: .center, spacing: 8) {
            TaskCheckButton(occurrence: occurrence)
            NavigationLink {
                TaskDetailView(taskID: occurrence.taskID)
            } label: {
                HStack(spacing: 10) {
                    if showIcon, let task { TaskIcon(task: task) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.title(of: occurrence))
                            .strikethrough(closed)
                            .foregroundStyle(closed ? .secondary : .primary)
                        if !chips.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(chips.indices, id: \.self) { i in chips[i] }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Avatars sit at the end of the row, so a title without labels stays centred.
                    AssigneeAvatars(task: task)
                }
            }
        }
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
                Button { store.postponeToTomorrow(occurrence) } label: { Label("Na zítra", systemImage: "sunrise") }
                    .tint(Theme.postponed)
                Button { store.skip(occurrence) } label: { Label("Přeskočit", systemImage: "forward.end") }
                    .tint(Theme.skipped)
            }
        }
        .modifier(TaskActions(occurrence: occurrence, pickingDate: $pickingDate))
    }
}

/// The little picture in front of a task: the room's symbol for chores, the category for reminders.
struct TaskIcon: View {
    @Environment(AppStore.self) private var store
    let task: TaskItem
    var size: CGFloat = 28

    var body: some View {
        if task.kind == .home, let room = store.room(task.roomID) {
            RoomIconBadge(room: room, size: size)
        } else {
            plainIcon
        }
    }

    @ViewBuilder private var plainIcon: some View {
        let (symbol, color): (String, Color) = {
            if task.kind == .home {
                if let room = store.room(task.roomID) { return (room.symbolName, Color(hex: room.colorHex)) }
                return ("house.fill", Theme.home)
            }
            if let c = store.category(task.categoryID) { return ("bell.fill", Color(hex: c.colorHex)) }
            return ("bell.fill", Theme.personal)
        }()
        Image(systemName: symbol)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: size * 0.32, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A habit as a coloured card on Dnes. The circle ticks it off, a tap anywhere else opens it and
/// a long press offers the rest (tomorrow, skip).
struct HabitCard: View {
    @Environment(AppStore.self) private var store
    let habit: Habit
    let day: LocalDate
    var isMoved = false
    let colorIndex: Int
    /// The last card of an odd number fills the whole row and is lower.
    var isWide = false
    @State private var editing = false

    var body: some View {
        let status = store.habitStatus(habit, on: day)
        let done = store.doneSlots(habit, on: day)
        let canCheck = day <= store.today
        let closed = status == .done || status == .skipped
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Button { store.toggleHabit(habit, on: day) } label: {
                    Image(systemName: status == .done ? "checkmark.circle.fill"
                          : status == .skipped ? "forward.end.circle.fill"
                          : done > 0 ? "circle.lefthalf.filled" : "circle")
                        .font(.title2)
                        .foregroundStyle(status == .skipped ? Theme.muted : Theme.accent)
                        .contentTransition(.symbolEffect(.replace))
                        .sparkleBurst(when: status == .done, color: Color(hex: habit.colorHex))
                        .frame(width: 44, height: 44, alignment: .topLeading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canCheck)
                .opacity(canCheck ? 1 : 0.4)
                .accessibilityLabel(status == .done ? "Zrušit splnění \(habit.name)" : "Splnit \(habit.name)")
                Spacer(minLength: 0)
                HabitIcon(icon: habit.emoji, color: Theme.text.opacity(0.75), font: .title3)
                    .frame(width: 40, height: 40)
                    .glass(Theme.card, in: Circle(), solid: 0.5)
                    .accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .font(.callout.weight(.medium))
                    .strikethrough(status == .skipped)
                    .lineLimit(2)
                    .foregroundStyle(Theme.text)
                Text(detail(status: status, done: done, closed: closed))
                    .font(.footnote)
                    .foregroundStyle(isMoved && !closed ? Theme.warm : Theme.text.opacity(0.85))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: isWide ? 104 : 138, alignment: .topLeading)
        .glass(Theme.habitGradient(colorIndex), in: RoundedRectangle(cornerRadius: 24, style: .continuous), solid: 1)
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onTapGesture { editing = true }
        .contextMenu {
            if canCheck {
                Button { store.setHabit(habit, on: day, status: closed ? nil : .done) } label: {
                    Label(closed ? "Zrušit splnění" : "Splněno", systemImage: closed ? "arrow.uturn.backward" : "checkmark")
                }
                if !closed {
                    if day == store.today {
                        Button { store.postponeHabit(habit) } label: { Label("Na zítra", systemImage: "sunrise") }
                    }
                    Button { store.setHabit(habit, on: day, status: .skipped) } label: {
                        Label("Přeskočit", systemImage: "forward.end")
                    }
                }
            }
            Divider()
            Button { editing = true } label: { Label("Upravit", systemImage: "pencil") }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Upravit") { editing = true }
        .sheet(isPresented: $editing) { HabitFormView(existing: habit) }
    }

    private func detail(status: HabitDayStatus, done: Int, closed: Bool) -> String {
        if status == .done { return "Splněno" }
        if status == .skipped { return "Přeskočeno" }
        if isMoved { return "Přesunuto · " + CzechFormat.ago(day, today: store.today) }
        return habit.timesPerDay > 1 ? "Ráno i večer \(done)/2" : habit.timing.czech
    }
}
