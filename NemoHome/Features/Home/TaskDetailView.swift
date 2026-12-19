import SwiftUI
import NemoCore

/// Detail of a reminder or household chore: plan, next date, who, and full history.
struct TaskDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let taskID: UUID
    @State private var editing = false
    @State private var confirmDelete = false

    var body: some View {
        if let task = store.task(taskID) {
            content(task)
        } else {
            ContentUnavailableView("Úkol neexistuje", systemImage: "trash")
        }
    }

    private func content(_ task: TaskItem) -> some View {
        let next = store.planner.nextOpenOccurrence(of: taskID)
        let history = store.planner.history(of: taskID)
        let last = store.planner.lastCompletion(of: taskID)
        let events = store.planner.events.filter { $0.taskID == taskID }.sorted { $0.timestamp > $1.timestamp }

        return List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(task.title).font(.title2.bold())
                    if !task.notes.isEmpty { Text(task.notes).foregroundStyle(.secondary) }
                    HStack(spacing: 6) {
                        if let room = store.room(task.roomID) {
                            Chip(text: room.name, symbol: room.symbolName, color: Color(hex: room.colorHex))
                        }
                        if let c = store.category(task.categoryID) { Chip(text: c.name, color: Color(hex: c.colorHex)) }
                        if task.priority != .none {
                            Chip(text: "Priorita: \(task.priority.czech.lowercased())", color: Theme.color(for: task.priority))
                        }
                        if task.isShared { Chip(text: "Sdílené", symbol: "person.2", color: Theme.home) }
                    }
                }
                .padding(.vertical, 4)
                if task.isDeleted {
                    Button { store.restoreTask(task.id) } label: { Label("Obnovit z Koše", systemImage: "arrow.uturn.backward") }
                }
            }

            Section("Plán") {
                LabeledContent("Opakování", value: task.recurrence?.czechDescription ?? "Jednorázově")
                if let next {
                    LabeledContent("Další termín") {
                        Text(next.isUndated ? "Bez termínu" : CzechFormat.relative(next.effectiveDate, today: store.today))
                            .foregroundStyle(next.isOverdue(today: store.today) ? Theme.overdue : .secondary)
                    }
                    if next.wasPostponed {
                        LabeledContent("Původně", value: CzechFormat.shortDate(next.scheduledDate))
                    }
                }
                if let time = task.dueTime { LabeledContent("Čas", value: time.formatted) }
                let assignees = task.assigneeIDs.compactMap { store.member($0) }
                if !assignees.isEmpty {
                    LabeledContent("Má na starosti") {
                        HStack {
                            AssigneeAvatars(task: task, size: 22)
                            Text(assignees.map(\.displayName).joined(separator: ", "))
                        }
                    }
                } else if task.isShared {
                    LabeledContent("Má na starosti", value: "Kdokoli")
                }
                if let last {
                    LabeledContent("Naposledy splněno") {
                        Text(lastText(last))
                    }
                }
            }

            if let next, next.isOpen {
                Section {
                    TaskRow(occurrence: next, showDate: true)
                } header: {
                    Text("Aktuální výskyt")
                } footer: {
                    Text("Odložení změní jen tento výskyt. Přeskočení ho nezapočítá jako splněný a další termín zůstane podle plánu.")
                }
            }

            Section("Historie provedení (\(history.count))") {
                if history.isEmpty { Text("Zatím žádná").foregroundStyle(.secondary) }
                ForEach(history) { occ in
                    HStack(alignment: .firstTextBaseline) {
                        Image(systemName: occ.status == .done ? "checkmark.circle.fill" : "forward.end.circle.fill")
                            .foregroundStyle(occ.status == .done ? Theme.done : Theme.skipped)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(CzechFormat.shortDate(occ.closedAt.map { LocalDate(date: $0) } ?? occ.effectiveDate))
                            HStack(spacing: 6) {
                                Text(occ.status.czech)
                                if let who = store.member(occ.closedBy) { Text("· \(who.displayName)") }
                                if occ.wasPostponed { Text("· odloženo \(occ.postponeCount)×") }
                            }
                            .font(.caption).foregroundStyle(.secondary)
                            if !occ.note.isEmpty { Text(occ.note).font(.caption).italic() }
                        }
                        Spacer()
                        if let who = store.member(occ.closedBy) { MemberAvatar(member: who, size: 22) }
                    }
                    .swipeActions {
                        Button { store.reopen(occ) } label: { Label("Vrátit", systemImage: "arrow.uturn.backward") }
                    }
                }
            }

            Section("Změny") {
                ForEach(events.prefix(20)) { e in
                    HStack {
                        Text(eventText(e)).font(.subheadline)
                        Spacer()
                        Text(e.timestamp.formatted(.dateTime.day().month().hour().minute().locale(CzechFormat.locale)))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                Button { store.duplicateTask(task.id) } label: { Label("Duplikovat", systemImage: "plus.square.on.square") }
                if !task.isDeleted {
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Smazat", systemImage: "trash") }
                }
            }
        }
        .navigationTitle(task.kind == .home ? "Domácí úkol" : "Úkol")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Upravit") { editing = true } }
        .sheet(isPresented: $editing) { TaskFormView(mode: .edit(task, occurrence: next)) }
        .confirmationDialog("Smazat „\(task.title)“?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Smazat (30 dní v Koši)", role: .destructive) {
                store.deleteTask(task.id)
                dismiss()
            }
        }
    }

    private func lastText(_ occ: TaskOccurrence) -> String {
        let day = occ.closedAt.map { LocalDate(date: $0) } ?? occ.effectiveDate
        var text = CzechFormat.shortDate(day) + " (" + CzechFormat.ago(day, today: store.today) + ")"
        if let who = store.member(occ.closedBy) { text += ", " + who.displayName }
        return text
    }

    private func eventText(_ e: OccurrenceEvent) -> String {
        let who = store.member(e.actorID)?.displayName ?? "Někdo"
        switch e.kind {
        case .created: return "Naplánováno na \(e.toDate.map(CzechFormat.shortDate) ?? "")"
        case .completed: return "\(who) splnil(a)"
        case .skipped: return "\(who) přeskočil(a)"
        case .postponed:
            return "\(who) odložil(a) z \(e.fromDate.map(CzechFormat.shortDate) ?? "") na \(e.toDate.map(CzechFormat.shortDate) ?? "")"
        case .reopened: return "\(who) vrátil(a) mezi otevřené"
        case .edited: return "\(who) upravil(a) výskyt"
        case .assigned: return "\(who) přiřadil(a)"
        }
    }
}

// MARK: - Reminders (smart lists)

struct RemindersView: View {
    enum SmartList: String, CaseIterable, Identifiable {
        case today = "Dnes"
        case tomorrow = "Zítra"
        case week = "Tento týden"
        case upcoming = "Nadcházející"
        case undated = "Bez termínu"
        case overdue = "Po termínu"
        case done = "Dokončené"
        var id: String { rawValue }
    }

    enum Sort: String, CaseIterable, Identifiable {
        case date = "Data"
        case priority = "Priority"
        case name = "Názvu"
        var id: String { rawValue }
    }

    @Environment(AppStore.self) private var store
    @State private var list: SmartList = .today
    @State private var sort: Sort = .date
    @State private var priorityFilter: Priority?
    @State private var categoryFilter: UUID?
    @State private var showTrash = false

    var body: some View {
        let items = filtered()
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(SmartList.allCases) { l in
                            let count = occurrences(for: l).count
                            Button { list = l } label: {
                                HStack(spacing: 4) {
                                    Text(l.rawValue)
                                    if l != .done && count > 0 { Text("\(count)").foregroundStyle(.secondary) }
                                }
                                .font(.subheadline)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(list == l ? listColor(l).opacity(0.18) : Theme.card, in: Capsule())
                                .foregroundStyle(list == l ? listColor(l) : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            Section {
                if items.isEmpty {
                    EmptyHint(text: list == .overdue ? "Nic po termínu" : "Nic tu není", symbol: "checkmark.circle")
                }
                ForEach(items) { TaskRow(occurrence: $0, showDate: list != .today && list != .tomorrow && list != .undated) }
            }
        }
        .contentMargins(.bottom, 90, for: .scrollContent)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Řadit podle", selection: $sort) {
                        ForEach(Sort.allCases) { Text("Řadit podle \($0.rawValue.lowercased())").tag($0) }
                    }
                    Picker("Priorita", selection: $priorityFilter) {
                        Text("Všechny priority").tag(Priority?.none)
                        ForEach(Priority.allCases.reversed(), id: \.self) { Text($0.czech).tag(Priority?.some($0)) }
                    }
                    Picker("Kategorie", selection: $categoryFilter) {
                        Text("Všechny kategorie").tag(UUID?.none)
                        ForEach(store.categories.filter { $0.scope == .task }) { Text($0.name).tag(UUID?.some($0.id)) }
                    }
                    Divider()
                    Button { showTrash = true } label: { Label("Koš", systemImage: "trash") }
                } label: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                }
            }
        }
        .sheet(isPresented: $showTrash) { TrashView() }
    }

    private func listColor(_ l: SmartList) -> Color {
        switch l {
        case .overdue: return Theme.overdue
        case .done: return Theme.done
        default: return Theme.personal
        }
    }

    /// Reminders only (household chores live in rooms).
    private func occurrences(for list: SmartList) -> [TaskOccurrence] {
        let today = store.today
        let all = store.planner.liveOccurrences.filter { store.task(for: $0)?.kind == .reminder }
        switch list {
        case .today: return all.filter { $0.isOpen && !$0.isUndated && $0.effectiveDate == today }
        case .tomorrow: return all.filter { $0.isOpen && !$0.isUndated && $0.effectiveDate == today.adding(days: 1) }
        case .week: return all.filter { $0.isOpen && !$0.isUndated && $0.effectiveDate >= today && $0.effectiveDate <= today.startOfWeek.adding(days: 6) }
        case .upcoming: return all.filter { $0.isOpen && !$0.isUndated && $0.effectiveDate > today }
        case .undated: return all.filter { $0.isOpen && $0.isUndated }
        case .overdue: return all.filter { $0.isOverdue(today: today) }
        case .done: return all.filter { !$0.isOpen }
        }
    }

    private func filtered() -> [TaskOccurrence] {
        var items = occurrences(for: list).filter { occ in
            let task = store.task(for: occ)
            return (priorityFilter == nil || task?.priority == priorityFilter)
                && (categoryFilter == nil || task?.categoryID == categoryFilter)
        }
        switch sort {
        case .date:
            items.sort { list == .done ? ($0.closedAt ?? .distantPast) > ($1.closedAt ?? .distantPast) : store.occurrenceOrder($0, $1) }
        case .priority:
            items.sort { (store.task(for: $0)?.priority ?? .none) > (store.task(for: $1)?.priority ?? .none) }
        case .name:
            items.sort { store.title(of: $0).localizedCompare(store.title(of: $1)) == .orderedAscending }
        }
        return items
    }
}

struct TrashView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var confirmEmpty = false

    var body: some View {
        NavigationStack {
            List {
                if store.planner.deletedTasks.isEmpty {
                    ContentUnavailableView("Koš je prázdný", systemImage: "trash")
                }
                ForEach(store.planner.deletedTasks) { task in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(task.title)
                            if let deleted = task.deletedAt {
                                Text("Smazáno " + deleted.formatted(.dateTime.day().month().locale(CzechFormat.locale)))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Button("Obnovit") { store.restoreTask(task.id) }
                            .buttonStyle(.bordered)
                    }
                }
            }
            .navigationTitle("Koš")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vysypat", role: .destructive) { confirmEmpty = true }
                        .disabled(store.planner.deletedTasks.isEmpty)
                }
                ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { dismiss() } }
            }
            .confirmationDialog("Natrvalo smazat všechny úkoly v Koši včetně historie?", isPresented: $confirmEmpty,
                                titleVisibility: .visible) {
                Button("Vysypat Koš", role: .destructive) { store.emptyTrash() }
            }
            .safeAreaInset(edge: .bottom) {
                Text("Smazané úkoly se po 30 dnech odstraní natrvalo.")
                    .font(.footnote).foregroundStyle(.secondary).padding()
            }
        }
    }
}
