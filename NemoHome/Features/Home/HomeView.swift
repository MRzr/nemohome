import SwiftUI
import NemoCore

struct HomeView: View {
    enum Segment: String, CaseIterable, Identifiable {
        case rooms = "Místnosti"
        case reminders = "Připomínky"
        case members = "Členové"
        var id: String { rawValue }
    }

    @Environment(AppStore.self) private var store
    @State private var segment: Segment = .rooms

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Zobrazení", selection: $segment) {
                    ForEach(Segment.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 8)

                switch segment {
                case .rooms: RoomsGrid()
                case .reminders: RemindersView()
                case .members: MembersView()
                }
            }
            .background(Theme.background)
            .navigationTitle(store.household.name)
        }
    }
}

// MARK: - Rooms

struct RoomsGrid: View {
    @Environment(AppStore.self) private var store
    @State private var addingRoom = false
    @State private var reordering = false

    var body: some View {
        let todayHome = store.todayOccurrences(.home).filter(\.isOpen)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Dnes v domácnosti", symbol: "house.fill", color: Theme.home,
                                      trailing: "\(todayHome.count)")
                        if todayHome.isEmpty {
                            EmptyHint(text: "Dnes je doma hotovo")
                        } else {
                            ForEach(todayHome) { occ in
                                HStack {
                                    Text(store.title(of: occ))
                                    Spacer()
                                    if let room = store.room(store.task(for: occ)?.roomID) {
                                        Image(systemName: room.symbolName).foregroundStyle(Color(hex: room.colorHex))
                                    }
                                    AssigneeAvatars(task: store.task(for: occ), size: 22)
                                    Button { store.complete(occ) } label: {
                                        Image(systemName: "circle").font(.title3).foregroundStyle(Theme.home)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Splnit \(store.title(of: occ))")
                                }
                                .font(.subheadline)
                            }
                        }
                    }
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(store.sortedRooms) { room in
                        NavigationLink { RoomDetailView(roomID: room.id) } label: { RoomTile(room: room) }
                            .buttonStyle(.plain)
                    }
                    Button { addingRoom = true } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "plus").font(.title2)
                            Text("Přidat místnost").font(.subheadline)
                        }
                        .frame(maxWidth: .infinity, minHeight: 110)
                        .foregroundStyle(.secondary)
                        .background(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6])).foregroundStyle(.secondary.opacity(0.5)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
            .padding(.bottom, 80)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { reordering = true } label: { Image(systemName: "arrow.up.arrow.down") }
                    .accessibilityLabel("Seřadit místnosti")
            }
        }
        .sheet(isPresented: $addingRoom) { RoomFormView(existing: nil) }
        .sheet(isPresented: $reordering) { RoomOrderView() }
    }
}

struct RoomTile: View {
    @Environment(AppStore.self) private var store
    let room: Room

    var body: some View {
        let tasks = store.planner.activeTasks.filter { $0.roomID == room.id }
        let open = tasks.compactMap { store.planner.nextOpenOccurrence(of: $0.id) }
        let dueToday = open.filter { $0.effectiveDate == store.today }.count
        let overdue = open.filter { $0.isOverdue(today: store.today) }.count
        let color = Color(hex: room.colorHex)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: room.symbolName)
                    .font(.title3)
                    .foregroundStyle(color)
                    .frame(width: 38, height: 38)
                    .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                Spacer()
                if overdue > 0 {
                    Text("\(overdue)").font(.caption.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(Theme.overdue, in: Capsule())
                        .accessibilityLabel("\(overdue) po termínu")
                }
            }
            Text(room.name).font(.headline).lineLimit(1)
            Text(dueToday > 0 ? "Dnes \(dueToday) · celkem \(tasks.count)" : Czech.count(tasks.count, "úkol", "úkoly", "úkolů"))
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct RoomOrderView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.sortedRooms) { room in
                    Label(room.name, systemImage: room.symbolName).foregroundStyle(.primary)
                }
                .onMove { store.moveRooms(from: $0, to: $1) }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Pořadí místností")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { dismiss() } } }
        }
    }
}

struct RoomFormView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let existing: Room?
    @State private var name = ""
    @State private var symbol = "house"
    @State private var colorHex = "#14A39A"

    static let symbols = ["house", "fork.knife", "sofa", "bed.double", "teddybear", "shower", "toilet", "door.left.hand.open",
                          "desktopcomputer", "wrench.and.screwdriver", "leaf", "car", "washer", "tshirt", "pawprint",
                          "dumbbell", "books.vertical", "stairs", "sun.max", "archivebox"]

    var body: some View {
        NavigationStack {
            Form {
                TextField("Název místnosti", text: $name)
                Section("Ikona") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 12) {
                        ForEach(Self.symbols, id: \.self) { s in
                            Image(systemName: s)
                                .font(.title3)
                                .frame(width: 44, height: 44)
                                .background(symbol == s ? Color(hex: colorHex).opacity(0.25) : .clear,
                                            in: RoundedRectangle(cornerRadius: 10))
                                .onTapGesture { symbol = s }
                                .accessibilityAddTraits(.isButton)
                        }
                    }
                }
                Section("Barva") {
                    ColorPickerRow(selection: $colorHex)
                }
            }
            .navigationTitle(existing == nil ? "Nová místnost" : "Upravit místnost")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit") {
                        if var room = existing {
                            room.name = name; room.symbolName = symbol; room.colorHex = colorHex
                            store.updateRoom(room)
                        } else {
                            store.addRoom(Room(name: name, symbolName: symbol, colorHex: colorHex, sortIndex: 0))
                        }
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let r = existing { name = r.name; symbol = r.symbolName; colorHex = r.colorHex }
            }
        }
    }
}

struct RoomDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let roomID: UUID
    @State private var editing = false
    @State private var adding = false
    @State private var confirmDelete = false
    @State private var customizing: ChoreSuggestion?

    var body: some View {
        if let room = store.room(roomID) {
            let tasks = store.planner.activeTasks.filter { $0.roomID == roomID }
                .sorted {
                    (store.planner.nextOpenOccurrence(of: $0.id)?.effectiveDate ?? .distantFuture)
                        < (store.planner.nextOpenOccurrence(of: $1.id)?.effectiveDate ?? .distantFuture)
                }
            List {
                Section {
                    if tasks.isEmpty {
                        ContentUnavailableView("Žádné úkoly", systemImage: room.symbolName,
                                               description: Text("Přidej první pravidelný úkol pro tuto místnost."))
                    }
                    ForEach(tasks) { task in
                        if let occ = store.planner.nextOpenOccurrence(of: task.id) {
                            VStack(alignment: .leading, spacing: 4) {
                                TaskRow(occurrence: occ, showDate: true)
                                HStack(spacing: 6) {
                                    if let rule = task.recurrence {
                                        Text(rule.czechDescription)
                                    }
                                    if let last = store.planner.lastCompletion(of: task.id) {
                                        Text("· naposledy \(CzechFormat.ago(LocalDate(date: last.closedAt ?? Date()), today: store.today))")
                                    }
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding(.leading, 40)
                            }
                        } else {
                            NavigationLink(task.title) { TaskDetailView(taskID: task.id) }
                        }
                    }
                }
                Section {
                    Button { adding = true } label: { Label("Přidat vlastní úkol", systemImage: "plus") }
                }
                let existing = Set(tasks.map { $0.title.lowercased() })
                let suggestions = ChoreSuggestion.forRoom(named: room.name).filter { !existing.contains($0.title.lowercased()) }
                if !suggestions.isEmpty {
                    Section {
                        ForEach(suggestions) { suggestion in
                            HStack {
                                Button { customizing = suggestion } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(suggestion.title).foregroundStyle(.primary)
                                        Text(suggestion.czechInterval).font(.caption).foregroundStyle(.secondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                Button { addSuggestion(suggestion) } label: {
                                    Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Theme.home)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Přidat \(suggestion.title)")
                            }
                        }
                    } header: {
                        Text("Navrhované úkoly")
                    } footer: {
                        Text("Plus přidá úkol hned (začíná dnes). Klepnutím na název ho nejdřív upravíš, třeba kdy se dělal naposledy nebo kdo ho má na starost.")
                    }
                }
            }
            .contentMargins(.bottom, 90, for: .scrollContent)
            .navigationTitle(room.name)
            .toolbar {
                Menu {
                    Button { editing = true } label: { Label("Upravit místnost", systemImage: "pencil") }
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Smazat místnost", systemImage: "trash") }
                } label: { Image(systemName: "ellipsis.circle") }
            }
            .sheet(isPresented: $editing) { RoomFormView(existing: room) }
            .sheet(isPresented: $adding) { TaskFormView(mode: .new(.home, roomID: roomID)) }
            .sheet(item: $customizing) { suggestion in
                TaskFormView(mode: .new(.home, roomID: roomID, title: suggestion.title,
                                        rule: suggestion.rule(from: store.today)))
            }
            .confirmationDialog("Smazat místnost \(room.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Smazat, úkoly přesunout do Koše", role: .destructive) {
                    store.deleteRoom(room)
                    dismiss()
                }
            }
        } else {
            ContentUnavailableView("Místnost byla smazána", systemImage: "trash")
        }
    }
}

extension RoomDetailView {
    fileprivate func addSuggestion(_ suggestion: ChoreSuggestion) {
        let task = TaskItem(kind: .home, title: suggestion.title, roomID: roomID,
                            recurrence: suggestion.rule(from: store.today), isShared: true)
        store.addTask(task, date: store.today)
    }
}

// MARK: - Members

struct MembersView: View {
    @Environment(AppStore.self) private var store

    /// Kdokoli first, then you, then everyone else.
    private var orderedMembers: [HouseholdMember] {
        store.activeMembers.filter(\.isCurrentUser) + store.activeMembers.filter { !$0.isCurrentUser }
    }

    var body: some View {
        let horizon = store.today.adding(days: 7)
        let open = store.planner.liveOccurrences
            .filter { $0.isOpen && !$0.isUndated && $0.effectiveDate <= horizon }
            .sorted { $0.effectiveDate < $1.effectiveDate }
        List {
            let unassigned = open.filter {
                guard let task = store.task(for: $0) else { return false }
                return task.kind == .home && task.assigneeIDs.isEmpty
            }
            Section {
                if unassigned.isEmpty { EmptyHint(text: "Nic, co by mohl udělat kdokoli") }
                ForEach(unassigned) { TaskRow(occurrence: $0, showDate: true) }
            } header: {
                HStack(spacing: 8) {
                    Text("👥").font(.title3)
                    Text("Kdokoli").font(.headline)
                }
                .textCase(nil)
            }
            ForEach(orderedMembers) { member in
                let mine = open.filter { store.task(for: $0)?.isAssigned(to: member.id) == true }
                let doneThisMonth = store.planner.occurrences.filter {
                    $0.status == .done && $0.closedBy == member.id && $0.effectiveDate >= store.today.startOfMonth
                }.count
                Section {
                    if mine.isEmpty { EmptyHint(text: "Tento týden nic přiřazeného") }
                    ForEach(mine) { TaskRow(occurrence: $0, showDate: true) }
                } header: {
                    HStack(spacing: 8) {
                        MemberAvatar(member: member, size: 26)
                        Text(member.displayName + (member.isCurrentUser ? " (ty)" : "")).font(.headline)
                        Spacer()
                        Text("Tento měsíc splněno \(doneThisMonth)").font(.caption)
                    }
                    .textCase(nil)
                }
            }
            Section {
                Label("Pozvání dalších členů přes iCloud přijde ve Fázi 4.", systemImage: "person.badge.plus")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .contentMargins(.bottom, 90, for: .scrollContent)
    }
}
