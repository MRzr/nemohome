import SwiftUI
import NemoCore

/// Create or edit a personal task (always one-off, date optional) or a household chore
/// (always starts today, can say when it was last done, can have several people in charge).
struct TaskFormView: View {
    enum Mode {
        case new(TaskItem.Kind, roomID: UUID? = nil, date: LocalDate? = nil, title: String = "", rule: RecurrenceRule? = nil)
        case edit(TaskItem, occurrence: TaskOccurrence?)
    }

    enum Scope: String, CaseIterable, Identifiable {
        case allFuture = "Všechny budoucí"
        case thisOnly = "Jen tento výskyt"
        var id: String { rawValue }
    }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let mode: Mode

    @State private var kind: TaskItem.Kind = .reminder
    @State private var title = ""
    @State private var notes = ""
    @State private var hasDate = true
    @State private var date = Date()
    @State private var hasTime = false
    @State private var time = Date()
    @State private var priority: Priority = .none
    @State private var categoryID: UUID?
    @State private var roomID: UUID?
    @State private var assignees: Set<UUID> = []
    @State private var isShared = false
    @State private var repeats = true
    @State private var recurrence = RecurrenceDraft(rule: nil, defaultStart: .today())
    @State private var knowsLastDone = false
    @State private var lastDone = Date()
    @State private var reminderOffsets: [Int] = []
    @State private var scope: Scope = .allFuture
    @State private var loaded = false

    private var isEdit: Bool { if case .edit = mode { return true } else { return false } }
    private var editingOccurrence: TaskOccurrence? { if case .edit(_, let occ) = mode { return occ } else { return nil } }
    private var editingRecurring: Bool { if case .edit(let t, _) = mode { return t.isRecurring } else { return false } }
    private var isHome: Bool { kind == .home }
    /// Chores keep their date in the recurrence rule; only "this occurrence" edits pick a day.
    private var showsDatePicker: Bool { !isHome || scope == .thisOnly || !repeats }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(isHome ? "Např. Vyčistit pračku" : "Např. Zaplatit fakturu", text: $title)
                        .font(.title3)
                    if !isHome {
                        TextField("Poznámka", text: $notes, axis: .vertical)
                            .lineLimit(1...5)
                    }
                }

                if isEdit && editingRecurring && editingOccurrence != nil {
                    Section {
                        Picker("Upravit", selection: $scope) {
                            ForEach(Scope.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    } footer: {
                        Text(scope == .thisOnly
                             ? "Změní se jen název, čas a datum tohoto výskytu. Pravidlo opakování zůstane."
                             : "Změna platí od dneška. Historie splnění zůstane zachována.")
                    }
                }

                if !isEdit {
                    Section {
                        Picker("Typ", selection: $kind.animation()) {
                            Text("Osobní úkol").tag(TaskItem.Kind.reminder)
                            Text("Domácnost").tag(TaskItem.Kind.home)
                        }
                        .pickerStyle(.segmented)
                    }
                }

                whenSection

                if isHome && repeats && scope == .allFuture {
                    Section("Opakování") {
                        RecurrenceSection(draft: $recurrence, showAnchor: true, showDates: false)
                    }
                    if !isEdit { lastDoneSection }
                }

                if scope == .allFuture {
                    if isHome {
                        Section("Domácnost") {
                            Picker("Místnost", selection: $roomID) {
                                Text("Bez místnosti").tag(UUID?.none)
                                ForEach(store.sortedRooms) { Label($0.name, systemImage: $0.symbolName).tag(UUID?.some($0.id)) }
                            }
                        }
                        assigneeSection
                    } else {
                        Section("Podrobnosti") {
                            Picker("Priorita", selection: $priority) {
                                ForEach(Priority.allCases, id: \.self) { Text($0.czech).tag($0) }
                            }
                            Picker("Kategorie", selection: $categoryID) {
                                Text("Žádná").tag(UUID?.none)
                                ForEach(store.categories.filter { $0.scope == .task }) { Text($0.name).tag(UUID?.some($0.id)) }
                            }
                            Toggle("Sdílet s domácností", isOn: $isShared.animation())
                        }
                        if isShared { assigneeSection }
                    }

                    if hasTime && (hasDate || isHome) {
                        reminderSection
                    }
                }
            }
            .navigationTitle(isEdit ? "Upravit" : (isHome ? "Domácí úkol" : "Osobní úkol"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit", action: save)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: load)
        }
    }

    // MARK: - Sections

    @ViewBuilder private var whenSection: some View {
        Section {
            if !isHome {
                Toggle("Datum", isOn: $hasDate.animation())
            }
            if hasDate && showsDatePicker {
                DatePicker("Datum", selection: $date, displayedComponents: .date)
            }
            if hasDate || isHome {
                Toggle("Čas", isOn: $hasTime.animation())
                if hasTime {
                    DatePicker("Čas", selection: $time, displayedComponents: .hourAndMinute)
                }
            }
        } header: {
            Text("Kdy")
        } footer: {
            if !isHome && !hasDate {
                Text("Úkol bez termínu je jen připomínka. Najdeš ho na kartě Dnes a v Připomínkách, dokud ho nesplníš.")
            } else if isHome && !isEdit {
                Text("Domácí úkol začíná dnes. Pokud víš, kdy se dělal naposledy, další termín se dopočítá.")
            }
        }
    }

    @ViewBuilder private var lastDoneSection: some View {
        Section {
            Toggle("Vím, kdy to bylo naposledy", isOn: $knowsLastDone.animation())
            if knowsLastDone {
                DatePicker("Naposledy hotovo", selection: $lastDone,
                           in: ...store.today.startOfDay(), displayedComponents: .date)
            }
        } footer: {
            if let next = nextPreview {
                let text = next < store.today
                    ? "Další termín: \(CzechFormat.relative(next, today: store.today)) – úkol bude po termínu."
                    : "Další termín: \(CzechFormat.relative(next, today: store.today))."
                Text(text)
            }
        }
    }

    private var assigneeSection: some View {
        Section {
            Button {
                assignees.removeAll()
            } label: {
                HStack {
                    Text("👥  Kdokoli").foregroundStyle(.primary)
                    Spacer()
                    if assignees.isEmpty { Image(systemName: "checkmark").foregroundStyle(.tint) }
                }
            }
            ForEach(store.activeMembers) { member in
                Button {
                    if assignees.contains(member.id) { assignees.remove(member.id) } else { assignees.insert(member.id) }
                } label: {
                    HStack {
                        Text("\(member.avatarEmoji)  \(member.displayName)\(member.id == store.me.id ? " (ty)" : "")")
                            .foregroundStyle(.primary)
                        Spacer()
                        if assignees.contains(member.id) { Image(systemName: "checkmark").foregroundStyle(.tint) }
                    }
                }
            }
        } header: {
            Text("Má na starosti")
        } footer: {
            Text("Můžeš vybrat i více lidí.")
        }
    }

    private var reminderSection: some View {
        Section {
            ForEach(reminderOffsets.indices, id: \.self) { i in
                Picker("Připomenutí \(i + 1)", selection: $reminderOffsets[i]) {
                    ForEach(Self.offsetOptions.indices, id: \.self) { j in
                        Text(Self.offsetOptions[j].1).tag(Self.offsetOptions[j].0)
                    }
                }
            }
            .onDelete { reminderOffsets.remove(atOffsets: $0) }
            Button {
                reminderOffsets.append(reminderOffsets.isEmpty ? 0 : 60)
            } label: { Label("Přidat připomenutí", systemImage: "bell.badge") }
        } header: {
            Text("Připomenutí")
        } footer: {
            Text("Upozornění se začnou posílat ve Fázi 5 (notifikace).")
        }
    }

    static let offsetOptions: [(Int, String)] = [
        (0, "V čas úkolu"), (5, "5 min předem"), (15, "15 min předem"), (30, "30 min předem"),
        (60, "1 h předem"), (120, "2 h předem"), (1440, "1 den předem"), (2880, "2 dny předem"),
    ]

    private var nextPreview: LocalDate? {
        guard knowsLastDone else { return nil }
        return Planner.nextDate(for: recurrence.rule, lastDone: LocalDate(date: lastDone))
    }

    // MARK: - Load & save

    private func load() {
        guard !loaded else { return }
        loaded = true
        switch mode {
        case .new(let k, let room, let d, let t, let rule):
            kind = k
            roomID = room
            title = t
            date = (d ?? store.today).startOfDay()
            hasDate = true
            isShared = k == .home
            recurrence = RecurrenceDraft(rule: rule, defaultStart: store.today)
            lastDone = store.today.adding(days: -1).startOfDay()
        case .edit(let task, let occ):
            kind = task.kind
            title = occ?.overrideTitle ?? task.title
            notes = task.notes
            priority = task.priority
            categoryID = task.categoryID
            roomID = task.roomID
            assignees = Set(task.assigneeIDs)
            isShared = task.isShared
            reminderOffsets = task.reminderOffsets
            repeats = task.kind == .home ? task.isRecurring : false
            hasDate = !(occ?.isUndated ?? false)
            let effective = occ?.effectiveDate ?? store.today
            date = effective.startOfDay()
            recurrence = RecurrenceDraft(rule: task.recurrence, defaultStart: effective)
            if let t = occ?.overrideTime ?? task.dueTime {
                hasTime = true
                time = effective.at(hour: t.hour, minute: t.minute)
            }
        }
    }

    private var timeOfDay: TimeOfDay? {
        guard hasTime, hasDate || isHome else { return nil }
        let c = Calendar.current.dateComponents([.hour, .minute], from: time)
        return TimeOfDay(c.hour ?? 9, c.minute ?? 0)
    }

    /// Members in a stable order (as listed in the household).
    private var assigneeList: [UUID] {
        guard isHome || isShared else { return [] }
        return store.members.map(\.id).filter { assignees.contains($0) }
    }

    private func save() {
        let cleanTitle = title.trimmingCharacters(in: .whitespaces)
        switch mode {
        case .new:
            if isHome {
                let rule = recurrence.rule.startingToday(store.today)
                let task = TaskItem(kind: .home, title: cleanTitle, roomID: roomID, dueTime: timeOfDay,
                                    reminderOffsets: hasTime ? reminderOffsets : [], recurrence: rule,
                                    assigneeIDs: assigneeList, isShared: true)
                store.addTask(task, date: store.today, lastDone: knowsLastDone ? LocalDate(date: lastDone) : nil)
            } else {
                let task = TaskItem(kind: .reminder, title: cleanTitle, notes: notes, priority: priority,
                                    categoryID: categoryID, dueTime: timeOfDay,
                                    reminderOffsets: timeOfDay != nil ? reminderOffsets : [],
                                    assigneeIDs: assigneeList, isShared: isShared)
                store.addTask(task, date: hasDate ? LocalDate(date: date) : nil)
            }
        case .edit(let original, let occ):
            if scope == .thisOnly, let occ {
                store.editOccurrenceOnly(occ, title: cleanTitle == original.title ? nil : cleanTitle,
                                         time: timeOfDay, date: LocalDate(date: date))
            } else {
                var task = original
                task.title = cleanTitle
                task.notes = isHome ? original.notes : notes
                task.priority = isHome ? original.priority : priority
                task.categoryID = isHome ? nil : categoryID
                task.roomID = isHome ? roomID : nil
                task.dueTime = timeOfDay
                task.reminderOffsets = timeOfDay != nil ? reminderOffsets : []
                // Personal tasks never repeat.
                task.recurrence = isHome && repeats ? recurrence.rule : nil
                task.assigneeIDs = assigneeList
                task.isShared = isHome || isShared
                store.updateTask(task)
                // A one-off task's date lives on its occurrence.
                if task.recurrence == nil, let occ, occ.isOpen {
                    if !hasDate && !isHome {
                        store.removeDate(occ)
                    } else if occ.isUndated || LocalDate(date: date) != occ.effectiveDate {
                        store.postpone(occ, to: LocalDate(date: date))
                    }
                }
            }
        }
        dismiss()
    }
}

private extension RecurrenceRule {
    /// Chores always start today (the form has no start date).
    func startingToday(_ today: LocalDate) -> RecurrenceRule {
        var rule = self
        rule.startDate = today
        rule.endDate = nil
        return rule
    }
}
