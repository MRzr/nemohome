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

        return NemoList {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(task.title).font(.title2.bold())
                    if !task.notes.isEmpty { Text(task.notes).foregroundStyle(Theme.muted) }
                    HStack(spacing: 6) {
                        if let room = store.room(task.roomID) {
                            Chip(text: room.name, symbol: room.symbolName, color: Color(hex: room.colorHex))
                        }
                        if let c = store.category(task.categoryID) { Chip(text: c.name, color: Color(hex: c.colorHex)) }
                        if task.isShared { Chip(text: "Sdílené", symbol: "person.2", color: Theme.home) }
                    }
                }
                .padding(.vertical, 4)
                if task.isDeleted {
                    Button { store.restoreTask(task.id) } label: { Label("Obnovit z Koše", systemImage: "arrow.uturn.backward") }
                }
            }

            NemoSection("Plán") {
                LabeledContent("Opakování") { Text(task.recurrence.map { task.kind == .home ? ChoreInterval(rule: $0).czech : $0.czechDescription } ?? "Jednorázově").foregroundStyle(Theme.muted) }
                if let next {
                    LabeledContent("Další termín") {
                        // Whatever was left undone moves to today by itself; nothing is late.
                        Text(next.isUndated ? "Bez termínu"
                             : CzechFormat.relative(max(next.effectiveDate, store.today), today: store.today))
                            .foregroundStyle(Theme.muted)
                    }
                    if next.wasPostponed || next.isOverdue(today: store.today) {
                        LabeledContent("Původně") { Text(CzechFormat.shortDate(next.scheduledDate)).foregroundStyle(Theme.muted) }
                    }
                }
                if let time = task.dueTime, next?.isUndated != true { LabeledContent("Čas") { Text(time.formatted).foregroundStyle(Theme.muted) } }
                let assignees = task.assigneeIDs.compactMap { store.member($0) }
                if let order = task.rotationOrder {
                    if let up = store.member(store.planner.currentTurn(of: taskID)) {
                        LabeledContent("Na řadě je") {
                            HStack {
                                MemberAvatar(member: up, size: 22)
                                Text(up.displayName).foregroundStyle(Theme.muted)
                            }
                        }
                    }
                    LabeledContent("Střídáte se") {
                        Text(order.compactMap { store.member($0)?.displayName }.joined(separator: ", ")).foregroundStyle(Theme.muted)
                    }
                    if let following = store.member(store.planner.nextInTurn(of: taskID)) {
                        Button { store.passTurn(taskID) } label: {
                            Label("Na řadu dát: \(following.displayName)", systemImage: "arrow.triangle.2.circlepath")
                        }
                    }
                } else if !assignees.isEmpty {
                    LabeledContent("Má na starosti") {
                        HStack {
                            AssigneeAvatars(memberIDs: task.assigneeIDs, size: 22)
                            Text(assignees.map(\.displayName).joined(separator: ", "))
                        }
                    }
                } else if task.isShared {
                    LabeledContent("Má na starosti") { Text("Kdokoli").foregroundStyle(Theme.muted) }
                }
                if let last {
                    LabeledContent("Naposledy splněno") {
                        Text(lastText(last)).foregroundStyle(Theme.muted)
                    }
                }
            }

            if let next, next.isOpen {
                Section {
                    TaskRow(occurrence: next, showDate: true, showIcon: false)
                } header: {
                    Text("Aktuální výskyt").foregroundStyle(Theme.muted)
                } footer: {
                    Text("Odložení změní jen tento výskyt. Přeskočení ho nezapočítá jako splněný a další termín zůstane podle plánu.").foregroundStyle(Theme.muted)
                }
            }

            NemoSection("Historie provedení") {
                if history.isEmpty { Text("Zatím žádná").foregroundStyle(Theme.muted) }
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
                            .font(.caption).foregroundStyle(Theme.muted)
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

            NemoSection("Změny") {
                ForEach(events.prefix(20)) { e in
                    HStack {
                        Text(eventText(e)).font(.subheadline)
                        Spacer()
                        Text(e.timestamp.formatted(.dateTime.day().month().hour().minute().locale(CzechFormat.locale)))
                            .font(.caption).foregroundStyle(Theme.muted)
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
        let member = store.member(e.actorID)
        func who(_ verb: String) -> String { "\(member?.displayName ?? "Někdo") \(member?.past(verb) ?? verb)" }
        switch e.kind {
        case .created: return "Naplánováno na \(e.toDate.map(CzechFormat.shortDate) ?? "")"
        case .completed: return "\(who("splnil"))"
        case .skipped: return "\(who("přeskočil"))"
        case .postponed:
            return "\(who("odložil")) z \(e.fromDate.map(CzechFormat.shortDate) ?? "") na \(e.toDate.map(CzechFormat.shortDate) ?? "")"
        case .reopened: return "\(who("vrátil")) mezi otevřené"
        case .edited: return "\(who("upravil")) výskyt"
        case .assigned: return "\(who("přiřadil"))"
        }
    }
}



struct TrashView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var confirmEmpty = false

    var body: some View {
        NavigationStack {
            NemoList {
                if store.planner.deletedTasks.isEmpty {
                    ContentUnavailableView("Koš je prázdný", systemImage: "trash")
                }
                ForEach(store.planner.deletedTasks) { task in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(task.title)
                            if let deleted = task.deletedAt {
                                Text("Smazáno " + deleted.formatted(.dateTime.day().month().locale(CzechFormat.locale)))
                                    .font(.caption).foregroundStyle(Theme.muted)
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
                ToolbarItem(placement: .bottomBar) {
                    Button("Obnovit vše") { store.restoreAllFromTrash() }
                        .disabled(store.planner.deletedTasks.isEmpty)
                }
            }
            .confirmationDialog("Natrvalo smazat všechny úkoly v Koši včetně historie?", isPresented: $confirmEmpty,
                                titleVisibility: .visible) {
                Button("Vysypat Koš", role: .destructive) { store.emptyTrash() }
            }
            .safeAreaInset(edge: .bottom) {
                Text("Smazané úkoly se po 30 dnech odstraní natrvalo.")
                    .font(.footnote).foregroundStyle(Theme.muted).padding()
            }
        }
    }
}
