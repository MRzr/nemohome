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
    /// The day picked in the sheet; the task moves once the sheet is gone.
    @State private var pickedDay: LocalDate?

    private var task: TaskItem? { store.task(for: occurrence) }

    func body(content: Content) -> some View {
        content
            .contextMenu { menu }
            // Moving right away would show "Zpět" under a sheet that is still closing and takes the tap.
            .sheet(isPresented: $pickingDate, onDismiss: {
                if let day = pickedDay { store.postpone(occurrence, to: day) }
                pickedDay = nil
            }) {
                DatePickSheet(title: "Odložit na", initial: max(store.today, occurrence.effectiveDate).adding(days: 1),
                              earliest: store.today) {
                    pickedDay = $0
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
            if let next = store.member(store.planner.nextInTurn(of: occurrence.taskID)) {
                Button { store.passTurn(occurrence.taskID) } label: {
                    Label("Na řadu dát: \(next.displayName)", systemImage: "arrow.triangle.2.circlepath")
                }
            }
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
        if !occurrence.isUndated, let time = occurrence.overrideTime ?? task?.dueTime {
            chips.append(Chip(text: time.formatted, symbol: "clock"))
        }
        if let room = store.room(task?.roomID) {
            if showRoom {
                chips.append(Chip(text: compact ? "" : room.name, symbol: room.symbolName, color: Color(hex: room.colorHex)))
            }
        } else if let category = store.category(task?.categoryID), !compact {
            chips.append(Chip(text: category.name, color: Color(hex: category.colorHex)))
        }
        if task?.isRotating == true && occurrence.isOpen && !compact {
            chips.append(Chip(text: "Střídáte se", symbol: "arrow.triangle.2.circlepath", color: Theme.home))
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
    let memberIDs: [UUID]
    var size: CGFloat = 20

    var body: some View {
        let members = memberIDs.compactMap { store.member($0) }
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
                    VStack(alignment: .leading, spacing: 5) {
                        Text(store.title(of: occurrence))
                            .strikethrough(closed)
                            .foregroundStyle(closed ? Theme.muted : Theme.text)
                        if !chips.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(chips.indices, id: \.self) { i in chips[i] }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Avatars sit at the end of the row, so a title without labels stays centred.
                    AssigneeAvatars(memberIDs: store.assigneeIDs(for: occurrence))
                }
            }
        }
        .swipeActions(edge: .leading) {
            if occurrence.isOpen {
                Button { store.complete(occurrence) } label: { Label("Splněno", systemImage: "checkmark") }
                    .tint(Theme.done.underWhite)
            } else {
                Button { store.reopen(occurrence) } label: { Label("Vrátit", systemImage: "arrow.uturn.backward") }
                    .tint(Theme.skipped.underWhite)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if occurrence.isOpen {
                Button { store.postponeToTomorrow(occurrence) } label: { Label("Na zítra", systemImage: "sunrise") }
                    .tint(Theme.postponed.underWhite)
                Button { store.skip(occurrence) } label: { Label("Přeskočit", systemImage: "forward.end") }
                    .tint(Theme.skipped.underWhite)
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

/// A habit in a list, checked off exactly like a task: circle on the left, then its icon and name.
/// Morning + evening habits fill the circle in two taps. Tapping the name opens its settings.
struct HabitRow: View {
    @Environment(AppStore.self) private var store
    let habit: Habit
    /// The day the check-in is recorded on.
    var day: LocalDate? = nil
    /// Listed on Today although its day has passed undone.
    var isMoved = false
    @State private var editing = false

    var body: some View {
        let day = day ?? store.today
        let status = store.habitStatus(habit, on: day)
        let done = store.doneSlots(habit, on: day)
        let color = Color(hex: habit.colorHex)
        let canCheck = day <= store.today
        let closed = status == .done || status == .skipped
        HStack(spacing: 10) {
            Button { store.toggleHabit(habit, on: day) } label: {
                Image(systemName: status == .done ? "checkmark.circle.fill"
                      : status == .skipped ? "forward.end.circle.fill"
                      : done > 0 ? "circle.lefthalf.filled" : "circle")
                    .font(.title3)
                    .foregroundStyle(status == .done ? Theme.done : status == .skipped ? Theme.skipped : Theme.habit)
                    .contentTransition(.symbolEffect(.replace))
                    .sparkleBurst(when: status == .done, color: color)
            }
            .buttonStyle(.plain)
            .disabled(!canCheck)
            .opacity(canCheck ? 1 : 0.4)
            .accessibilityLabel(status == .done ? "Zrušit splnění \(habit.name)" : "Splnit \(habit.name)")

            Button { editing = true } label: {
                HStack(spacing: 10) {
                    HabitIcon(icon: habit.emoji, color: color, font: .callout)
                        .frame(width: 28, height: 28)
                        .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    VStack(alignment: .leading, spacing: 5) {
                        Text(habit.name)
                            .strikethrough(closed)
                            .foregroundStyle(closed ? Theme.muted : Theme.text)
                        HStack(spacing: 6) {
                            Chip(text: habit.timesPerDay > 1 ? "Ráno i večer \(done)/2" : habit.timing.czech,
                                 symbol: habit.timing == .evening ? "moon.stars" : "sun.max", color: Theme.habit)
                            if isMoved && !closed {
                                Chip(text: "Přesunuto · " + CzechFormat.ago(day, today: store.today),
                                     symbol: "arrow.turn.up.right", color: Theme.postponed)
                            }
                            if status == .skipped { Chip(text: "Přeskočeno", color: Theme.skipped) }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if canCheck && !closed {
                if day == store.today {
                    Button { store.postponeHabit(habit) } label: { Label("Na zítra", systemImage: "sunrise") }
                        .tint(Theme.postponed.underWhite)
                }
                Button { store.setHabit(habit, on: day, status: .skipped) } label: { Label("Přeskočit", systemImage: "forward.end") }
                    .tint(Theme.skipped.underWhite)
            }
        }
        .swipeActions(edge: .leading) {
            if canCheck {
                Button { store.setHabit(habit, on: day, status: closed ? nil : .done) } label: {
                    Label(closed ? "Zrušit" : "Splněno", systemImage: closed ? "arrow.uturn.backward" : "checkmark")
                }
                .tint((closed ? Theme.skipped : Theme.done).underWhite)
            }
        }
        .sheet(isPresented: $editing) { HabitFormView(existing: habit) }
    }
}
