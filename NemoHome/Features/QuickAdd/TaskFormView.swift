import SwiftUI
import NemoCore

/// Create or edit a reminder or a household chore.
struct TaskFormView: View {
    enum Mode {
        case new(TaskItem.Kind, roomID: UUID? = nil, date: LocalDate? = nil, title: String = "")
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
    @State private var date = Date()
    @State private var hasTime = false
    @State private var time = Date()
    @State private var priority: Priority = .none
    @State private var categoryID: UUID?
    @State private var roomID: UUID?
    @State private var assigneeID: UUID?
    @State private var isShared = false
    @State private var repeats = false
    @State private var recurrence = RecurrenceDraft(rule: nil, defaultStart: .today())
    @State private var reminderOffsets: [Int] = []
    @State private var scope: Scope = .allFuture
    @State private var loaded = false

    private var isEdit: Bool { if case .edit = mode { return true } else { return false } }
    private var editingOccurrence: TaskOccurrence? { if case .edit(_, let occ) = mode { return occ } else { return nil } }
    private var editingRecurring: Bool { if case .edit(let t, _) = mode { return t.isRecurring } else { return false } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(kind == .home ? "Např. Vyčistit pračku" : "Např. Zaplatit fakturu", text: $title)
                        .font(.title3)
                    TextField("Poznámka", text: $notes, axis: .vertical)
                        .lineLimit(1...5)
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
                        Picker("Typ", selection: $kind) {
                            Text("Osobní úkol").tag(TaskItem.Kind.reminder)
                            Text("Domácnost").tag(TaskItem.Kind.home)
                        }
                        .pickerStyle(.segmented)
                    }
                }

                Section("Kdy") {
                    if scope == .thisOnly || !repeats {
                        DatePicker("Datum", selection: $date, displayedComponents: .date)
                    }
                    Toggle("Čas", isOn: $hasTime.animation())
                    if hasTime {
                        DatePicker("Čas", selection: $time, displayedComponents: .hourAndMinute)
                    }
                    if scope == .allFuture {
                        Toggle("Opakovat", isOn: $repeats.animation())
                    }
                }

                if repeats && scope == .allFuture {
                    Section("Opakování") {
                        RecurrenceSection(draft: $recurrence, showAnchor: true)
                    }
                }

                if scope == .allFuture {
                    if kind == .home {
                        Section("Domácnost") {
                            Picker("Místnost", selection: $roomID) {
                                Text("Bez místnosti").tag(UUID?.none)
                                ForEach(store.sortedRooms) { Label($0.name, systemImage: $0.symbolName).tag(UUID?.some($0.id)) }
                            }
                            assigneePicker
                        }
                    } else {
                        Section("Podrobnosti") {
                            Picker("Priorita", selection: $priority) {
                                ForEach(Priority.allCases, id: \.self) { Text($0.czech).tag($0) }
                            }
                            Picker("Kategorie", selection: $categoryID) {
                                Text("Žádná").tag(UUID?.none)
                                ForEach(store.categories.filter { $0.scope == .task }) { Text($0.name).tag(UUID?.some($0.id)) }
                            }
                            Toggle("Sdílet s domácností", isOn: $isShared)
                            if isShared { assigneePicker }
                        }
                    }

                    if hasTime {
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
            }
            .navigationTitle(isEdit ? "Upravit" : (kind == .home ? "Domácí úkol" : "Nový úkol"))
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

    private var assigneePicker: some View {
        Picker("Má na starosti", selection: $assigneeID) {
            Text("Kdokoli").tag(UUID?.none)
            ForEach(store.activeMembers) { Text("\($0.avatarEmoji) \($0.displayName)").tag(UUID?.some($0.id)) }
        }
    }

    static let offsetOptions: [(Int, String)] = [
        (0, "V čas úkolu"), (5, "5 min předem"), (15, "15 min předem"), (30, "30 min předem"),
        (60, "1 h předem"), (120, "2 h předem"), (1440, "1 den předem"), (2880, "2 dny předem"),
    ]

    private func load() {
        guard !loaded else { return }
        loaded = true
        switch mode {
        case .new(let k, let room, let d, let t):
            kind = k
            roomID = room
            title = t
            date = (d ?? store.today).startOfDay()
            repeats = k == .home
            isShared = k == .home
            recurrence = RecurrenceDraft(rule: nil, defaultStart: d ?? store.today)
        case .edit(let task, let occ):
            kind = task.kind
            title = occ?.overrideTitle ?? task.title
            notes = task.notes
            priority = task.priority
            categoryID = task.categoryID
            roomID = task.roomID
            assigneeID = task.assigneeID
            isShared = task.isShared
            reminderOffsets = task.reminderOffsets
            repeats = task.isRecurring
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
        guard hasTime else { return nil }
        let c = Calendar.current.dateComponents([.hour, .minute], from: time)
        return TimeOfDay(c.hour ?? 9, c.minute ?? 0)
    }

    private func save() {
        let cleanTitle = title.trimmingCharacters(in: .whitespaces)
        switch mode {
        case .new:
            let task = TaskItem(kind: kind, title: cleanTitle, notes: notes, priority: priority,
                                categoryID: kind == .reminder ? categoryID : nil,
                                roomID: kind == .home ? roomID : nil, dueTime: timeOfDay,
                                reminderOffsets: hasTime ? reminderOffsets : [],
                                recurrence: repeats ? recurrence.rule : nil,
                                assigneeID: (kind == .home || isShared) ? assigneeID : nil,
                                isShared: kind == .home || isShared)
            store.addTask(task, date: LocalDate(date: date))
        case .edit(let original, let occ):
            if scope == .thisOnly, let occ {
                store.editOccurrenceOnly(occ, title: cleanTitle == original.title ? nil : cleanTitle,
                                         time: timeOfDay, date: LocalDate(date: date))
            } else {
                var task = original
                task.title = cleanTitle
                task.notes = notes
                task.priority = priority
                task.categoryID = kind == .reminder ? categoryID : nil
                task.roomID = kind == .home ? roomID : nil
                task.dueTime = timeOfDay
                task.reminderOffsets = hasTime ? reminderOffsets : []
                task.recurrence = repeats ? recurrence.rule : nil
                task.assigneeID = (kind == .home || isShared) ? assigneeID : nil
                task.isShared = kind == .home || isShared
                store.updateTask(task)
                // A one-off task's date lives on its occurrence.
                if !repeats, let occ, occ.isOpen, LocalDate(date: date) != occ.effectiveDate {
                    store.postpone(occ, to: LocalDate(date: date))
                }
            }
        }
        dismiss()
    }
}
