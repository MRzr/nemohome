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
    @State private var date = Date()
    /// A reminder put on a particular day.
    @State private var hasDate = false
    /// …and at a particular time, with a notification.
    @State private var hasTime = false
    @State private var time = Date()
    /// Minutes before the time when the notification comes.
    @State private var notice = 0
    @State private var categoryID: UUID?
    @State private var roomID: UUID?
    @State private var assignees: Set<UUID> = []
    /// The assignees take turns…
    @State private var takesTurns = false
    /// …and this one is up first (or now).
    @State private var firstUp: UUID?
    /// Whose turn it was when the form opened.
    @State private var turnBefore: UUID?
    @AppStorage(AppFeature.choreTurns.key) private var turnsOn = true
    @State private var isShared = false
    @State private var interval = ChoreInterval(1, .weeks)
    @State private var start: ChoreStart = .first
    @State private var loaded = false

    private var isEdit: Bool { if case .edit = mode { return true } else { return false } }
    private var isHome: Bool { kind == .home }

    var body: some View {
        NavigationStack {
            NemoForm {
                if let typeSwitch { TypeSwitchSection(kind: typeSwitch) }

                Section {
                    TextField(isHome ? "Např. Vyčistit pračku" : "Např. Zaplatit fakturu", text: $title, prompt: Theme.hint(isHome ? "Např. Vyčistit pračku" : "Např. Zaplatit fakturu"))
                        .font(.title3)
                    if !isHome {
                        TextField("Poznámka", text: $notes, prompt: Theme.hint("Poznámka"), axis: .vertical)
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
        NemoSection("Jak často") {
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
            Text("Kdy").foregroundStyle(Theme.muted)
        } footer: {
            Text(choreFooter).foregroundStyle(Theme.muted)
        }

        NemoSection("Místnost") {
            Picker("Místnost", selection: $roomID) {
                Text("Bez místnosti").tag(UUID?.none)
                ForEach(store.sortedRooms) { Label($0.name, systemImage: $0.symbolName).tag(UUID?.some($0.id)) }
            }
        }
        assigneeSection
        if store.activeMembers.count > 1 && (turnsOn || takesTurns) { turnsSection }
    }

    /// "Jeden týden ty, další Matěj": see `ChoreRotation` for the rules.
    private var turnsSection: some View {
        Section {
            Toggle("Střídat se", isOn: Binding(get: { takesTurns && assigneeList.count > 1 }, set: { on in
                withAnimation {
                    // Nobody to take turns with yet: everyone does.
                    if on && assigneeList.count < 2 { assignees = Set(store.activeMembers.map(\.id)) }
                    takesTurns = on
                }
            }))
            if takesTurns && assigneeList.count > 1 {
                Picker(isEdit && turnBefore != nil ? "Na řadě je" : "Začíná", selection: Binding(get: { starter }, set: { firstUp = $0 })) {
                    ForEach(assigneeList, id: \.self) { id in
                        Text(store.member(id)?.displayName ?? "").tag(UUID?.some(id))
                    }
                }
            }
        } footer: {
            Text(takesTurns && assigneeList.count > 1
                 ? (ChoreRotation.isByWeek(interval)
                    ? "Každý týden od pondělí má úkol na starosti někdo jiný."
                    : "Po každém splnění přijde na řadu další.")
                    + " Když ho udělá někdo jiný nebo se přeskočí, zůstane příště na řadě stejný člověk."
                 : "Úkol má vždycky na starosti jen jeden z vás a Nemo to sám prohodí.").foregroundStyle(Theme.muted)
        }
    }

    private var starter: UUID? {
        if let firstUp, assigneeList.contains(firstUp) { return firstUp }
        return assigneeList.first
    }

    /// The chore's rotation as set in the form; the planner fills in the day it starts.
    private func rotation(for original: TaskItem?) -> ChoreRotation? {
        let people = assigneeList
        guard takesTurns, people.count > 1, let starter, let start = people.firstIndex(of: starter) else { return nil }
        if let old = original?.rotation, original?.isRotating == true, starter == turnBefore,
           Set(original?.assigneeIDs ?? []) == Set(people) { return old }
        return ChoreRotation(memberIDs: Array(people[start...] + people[..<start]), from: store.today,
                             away: original?.rotation?.away ?? [])
    }

    private var nextChoreDate: LocalDate {
        let day = LocalDate(date: date)
        if isEdit || start == .first { return day }
        return Planner.nextDate(for: interval.rule(from: day), lastDone: day) ?? day
    }

    private var choreFooter: String {
        let next = nextChoreDate
        let when = CzechFormat.relative(next, today: store.today).lowercased()
        let late = next < store.today ? ", úkol se ukáže rovnou na dnešku" : ""
        if isEdit {
            return "Změna platí pro celou řadu. Po splnění se další termín počítá od dne, kdy se úkol udělal."
        }
        return start == .lastDone
            ? "Další termín: \(when)\(late). Pak vždy \(interval.czech.lowercased()) od posledního splnění."
            : "Poprvé \(when), pak vždy \(interval.czech.lowercased()) od posledního splnění."
    }

    // MARK: - Personal task

    /// A reminder has no priority. Without a date it stays on Today until it's done; with a date
    /// it shows up on that day (and then stays on Today without a date). Never counts for the aquarium.
    @ViewBuilder private var personalSections: some View {
        Section {
            Toggle("Na určitý den", isOn: $hasDate.animation())
            if hasDate {
                DatePicker("Den", selection: $date, in: store.today.startOfDay()..., displayedComponents: .date)
                Toggle("V určitou hodinu", isOn: $hasTime.animation())
                if hasTime {
                    DatePicker("Čas", selection: $time, displayedComponents: .hourAndMinute)
                    Picker("Upozornit", selection: $notice) {
                        ForEach(Self.notices, id: \.minutes) { Text($0.title).tag($0.minutes) }
                    }
                }
            }
        } footer: {
            Text(hasDate && hasTime
                 ? "V nastavený čas přijde upozornění. Když připomínku neodškrtneš, zůstane pak na Dnes bez termínu."
                 : hasDate
                 ? "Připomínka se ukáže na kartě Dnes v ten den. Když ji neodškrtneš, zůstane pak na Dnes bez termínu. Do akvárka se nepočítá."
                 : "Bez dne uvidíš připomínku na kartě Dnes, dokud ji neodškrtneš.").foregroundStyle(Theme.muted)
        }
        Section {
            Picker("Kategorie", selection: $categoryID) {
                Text("Žádná").tag(UUID?.none)
                ForEach(store.categories.filter { $0.scope == .task }) { Text($0.name).tag(UUID?.some($0.id)) }
            }
            Toggle("Sdílet s domácností", isOn: $isShared.animation())
        }
        if isShared { assigneeSection }
    }

    private static let notices: [(minutes: Int, title: String)] = [
        (0, "V tu chvíli"), (10, "10 minut předem"), (30, "Půl hodiny předem"), (60, "Hodinu předem"),
        (120, "2 hodiny předem"), (1440, "Den předem"),
    ]

    private var chosenTime: TimeOfDay? {
        guard hasDate && hasTime else { return nil }
        let c = Calendar.current.dateComponents([.hour, .minute], from: time)
        return TimeOfDay(c.hour ?? 9, c.minute ?? 0)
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
            if let fair = store.fairShareSuggestion, let member = store.member(fair.memberID) {
                Button {
                    assignees = [member.id]
                } label: {
                    HStack(spacing: 8) {
                        Text("⚖️")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Spravedlivě: \(member.displayName)").foregroundStyle(.primary)
                            Text(store.fairShareExplanation).font(.caption).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        if assignees == [member.id] { Image(systemName: "checkmark").foregroundStyle(.tint) }
                    }
                }
            }
        } header: {
            Text("Má na starosti").foregroundStyle(Theme.muted)
        } footer: {
            Text("Můžeš vybrat i více lidí. „Spravedlivě“ navrhne toho, kdo za poslední měsíc udělal doma nejméně.").foregroundStyle(Theme.muted)
        }
    }

    // MARK: - Load & save

    private func load() {
        guard !loaded else { return }
        loaded = true
        // The next full hour, unless the reminder already has a time.
        let nextHour = min(21, Calendar.current.component(.hour, from: Date()) + 1)
        time = store.today.at(hour: nextHour, minute: 0)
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
                date = max(d ?? store.today, store.today).startOfDay()
                hasDate = (d ?? store.today) > store.today
            }
        case .edit(let task, let occ):
            kind = task.kind
            title = task.title
            notes = task.notes
            categoryID = task.categoryID
            roomID = task.roomID
            assignees = Set(task.assigneeIDs)
            takesTurns = task.isRotating
            turnBefore = store.planner.currentTurn(of: task.id)
            firstUp = turnBefore
            isShared = task.isShared
            if let rule = task.recurrence { interval = ChoreInterval(rule: rule) }
            let effective = task.kind == .home
                ? (store.planner.nextOpenOccurrence(of: task.id)?.effectiveDate ?? store.today)
                : (occ?.effectiveDate ?? store.today)
            date = max(effective, store.today).startOfDay()
            hasDate = task.kind == .reminder && occ.map { !$0.isUndated && $0.isOpen } == true
            if let t = occ?.overrideTime ?? task.dueTime, hasDate {
                hasTime = true
                time = store.today.at(hour: t.hour, minute: t.minute)
                let before = task.reminderOffsets.max() ?? 0
                notice = Self.notices.map(\.minutes).contains(before) ? before : 0
            }
        }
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
                                    assigneeIDs: assigneeList, rotation: rotation(for: nil), isShared: true)
                if start == .lastDone {
                    store.addTask(task, date: store.today, lastDone: day)
                } else {
                    store.addTask(task, date: day)
                }
            } else {
                let task = TaskItem(kind: .reminder, title: cleanTitle, notes: notes,
                                    categoryID: categoryID, dueTime: chosenTime,
                                    reminderOffsets: chosenTime == nil ? [] : [notice],
                                    assigneeIDs: assigneeList, isShared: isShared)
                store.addTask(task, date: hasDate ? day : nil)
            }
        case .edit(let original, let occ):
            var task = original
            task.title = cleanTitle
            task.assigneeIDs = assigneeList
            if isHome {
                task.rotation = rotation(for: original)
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
                task.priority = .none
                task.categoryID = categoryID
                task.roomID = nil
                task.dueTime = chosenTime
                task.reminderOffsets = chosenTime == nil ? [] : [notice]
                task.recurrence = nil
                task.isShared = isShared
                store.updateTask(task)
                if let occ, occ.isOpen {
                    if hasDate {
                        if occ.isUndated || occ.effectiveDate != day { store.setDate(occ, to: day) }
                    } else if !occ.isUndated {
                        store.removeDate(occ)
                    }
                }
            }
        }
        dismiss()
    }
}
