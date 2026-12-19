import SwiftUI
import NemoCore

/// Create or edit a personal task (always one-off, date optional) or a household chore.
///
/// A chore has only an interval and a starting point: either the day it was last done
/// (the next date is computed) or the first day it should be done. Editing a chore
/// always changes the whole series.
struct TaskFormView: View {
    enum Mode {
        case new(TaskItem.Kind, roomID: UUID? = nil, date: LocalDate? = nil, title: String = "",
                 interval: ChoreInterval? = nil)
        case edit(TaskItem, occurrence: TaskOccurrence?)
    }

    enum ChoreStart: String, CaseIterable, Identifiable {
        case lastDone = "Naposledy splněno"
        case first = "Poprvé"
        var id: String { rawValue }
    }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let mode: Mode
    var typeSwitch: Binding<NewItemKind>? = nil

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
    @State private var interval = ChoreInterval(1, .weeks)
    @State private var start: ChoreStart = .first
    @State private var reminderOffsets: [Int] = []
    @State private var loaded = false

    private var isEdit: Bool { if case .edit = mode { return true } else { return false } }
    private var isHome: Bool { kind == .home }

    var body: some View {
        NavigationStack {
            Form {
                if let typeSwitch { TypeSwitchSection(kind: typeSwitch) }

                Section {
                    TextField(isHome ? "Např. Vyčistit pračku" : "Např. Zaplatit fakturu", text: $title)
                        .font(.title3)
                    if !isHome {
                        TextField("Poznámka", text: $notes, axis: .vertical)
                            .lineLimit(1...5)
                    }
                }

                if isHome {
                    choreSections
                } else {
                    personalSections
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

    // MARK: - Household chore

    @ViewBuilder private var choreSections: some View {
        Section("Jak často") {
            Stepper(value: $interval.count, in: 1...365) {
                Text(interval.czech)
            }
            Picker("Jednotka", selection: $interval.unit) {
                ForEach(ChoreInterval.Unit.allCases, id: \.self) {
                    Text(ChoreInterval.unitName($0, count: 5).capitalized).tag($0)
                }
            }
            .pickerStyle(.segmented)
        }

        Section {
            if isEdit {
                DatePicker("Další termín", selection: $date, displayedComponents: .date)
            } else {
                Picker("Zadám", selection: $start) {
                    ForEach(ChoreStart.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                if start == .lastDone {
                    DatePicker("Naposledy splněno", selection: $date,
                               in: ...store.today.startOfDay(), displayedComponents: .date)
                } else {
                    DatePicker("Poprvé", selection: $date,
                               in: store.today.startOfDay()..., displayedComponents: .date)
                }
            }
        } header: {
            Text("Kdy")
        } footer: {
            Text(choreFooter)
        }

        Section("Místnost") {
            Picker("Místnost", selection: $roomID) {
                Text("Bez místnosti").tag(UUID?.none)
                ForEach(store.sortedRooms) { Label($0.name, systemImage: $0.symbolName).tag(UUID?.some($0.id)) }
            }
        }
        assigneeSection
    }

    private var nextChoreDate: LocalDate {
        let day = LocalDate(date: date)
        if isEdit || start == .first { return day }
        return Planner.nextDate(for: interval.rule(from: day), lastDone: day) ?? day
    }

    private var choreFooter: String {
        let next = nextChoreDate
        let when = CzechFormat.relative(next, today: store.today).lowercased()
        let late = next < store.today ? ", úkol bude po termínu" : ""
        if isEdit {
            return "Změna platí pro celou řadu. Po splnění se další termín počítá od dne, kdy se úkol udělal."
        }
        return start == .lastDone
            ? "Další termín: \(when)\(late). Pak vždy \(interval.czech.lowercased()) od posledního splnění."
            : "Poprvé \(when), pak vždy \(interval.czech.lowercased()) od posledního splnění."
    }

    // MARK: - Personal task

    @ViewBuilder private var personalSections: some View {
        Section {
            Toggle("Datum", isOn: $hasDate.animation())
            if hasDate {
                DatePicker("Datum", selection: $date, displayedComponents: .date)
                Toggle("Čas", isOn: $hasTime.animation())
                if hasTime {
                    DatePicker("Čas", selection: $time, displayedComponents: .hourAndMinute)
                }
            }
        } header: {
            Text("Kdy")
        } footer: {
            if !hasDate {
                Text("Úkol bez termínu je jen připomínka. Uvidíš ho na kartě Dnes, dokud ho nesplníš.")
            }
        }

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

        if hasDate && hasTime {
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

    static let offsetOptions: [(Int, String)] = [
        (0, "V čas úkolu"), (5, "5 min předem"), (15, "15 min předem"), (30, "30 min předem"),
        (60, "1 h předem"), (120, "2 h předem"), (1440, "1 den předem"), (2880, "2 dny předem"),
    ]

    // MARK: - Load & save

    private func load() {
        guard !loaded else { return }
        loaded = true
        switch mode {
        case .new(let k, let room, let d, let t, let iv):
            kind = k
            roomID = room
            title = t
            isShared = k == .home
            if let iv { interval = iv }
            if k == .home {
                start = .first
                date = max(d ?? store.today, store.today).startOfDay()
            } else {
                date = (d ?? store.today).startOfDay()
            }
        case .edit(let task, let occ):
            kind = task.kind
            title = task.title
            notes = task.notes
            priority = task.priority
            categoryID = task.categoryID
            roomID = task.roomID
            assignees = Set(task.assigneeIDs)
            isShared = task.isShared
            reminderOffsets = task.reminderOffsets
            if let rule = task.recurrence { interval = ChoreInterval(rule: rule) }
            hasDate = !(occ?.isUndated ?? false)
            let effective = task.kind == .home
                ? (store.planner.nextOpenOccurrence(of: task.id)?.effectiveDate ?? store.today)
                : (occ?.effectiveDate ?? store.today)
            date = effective.startOfDay()
            if task.kind == .reminder, let t = occ?.overrideTime ?? task.dueTime {
                hasTime = true
                time = effective.at(hour: t.hour, minute: t.minute)
            }
        }
    }

    private var timeOfDay: TimeOfDay? {
        guard !isHome, hasDate, hasTime else { return nil }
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
        let day = LocalDate(date: date)
        switch mode {
        case .new:
            if isHome {
                let task = TaskItem(kind: .home, title: cleanTitle, roomID: roomID,
                                    recurrence: interval.rule(from: day),
                                    assigneeIDs: assigneeList, isShared: true)
                if start == .lastDone {
                    store.addTask(task, date: store.today, lastDone: day)
                } else {
                    store.addTask(task, date: day)
                }
            } else {
                let task = TaskItem(kind: .reminder, title: cleanTitle, notes: notes, priority: priority,
                                    categoryID: categoryID, dueTime: timeOfDay,
                                    reminderOffsets: timeOfDay != nil ? reminderOffsets : [],
                                    assigneeIDs: assigneeList, isShared: isShared)
                store.addTask(task, date: hasDate ? day : nil)
            }
        case .edit(let original, let occ):
            var task = original
            task.title = cleanTitle
            task.assigneeIDs = assigneeList
            if isHome {
                task.roomID = roomID
                task.dueTime = nil
                task.reminderOffsets = []
                task.isShared = true
                let oldInterval = original.recurrence.map { ChoreInterval(rule: $0) }
                if oldInterval != interval || original.recurrence == nil {
                    task.recurrence = interval.rule(from: day)
                }
                store.updateTask(task)
                // The whole series: move the next open date if it was changed.
                if let next = store.planner.nextOpenOccurrence(of: task.id), next.effectiveDate != day {
                    store.postpone(next, to: day)
                }
            } else {
                task.notes = notes
                task.priority = priority
                task.categoryID = categoryID
                task.roomID = nil
                task.dueTime = timeOfDay
                task.reminderOffsets = timeOfDay != nil ? reminderOffsets : []
                task.recurrence = nil
                task.isShared = isShared
                store.updateTask(task)
                if let occ, occ.isOpen {
                    if !hasDate {
                        store.removeDate(occ)
                    } else if occ.isUndated || day != occ.effectiveDate {
                        store.postpone(occ, to: day)
                    }
                }
            }
        }
        dismiss()
    }
}
