import SwiftUI
import NemoCore

struct HomeView: View {
    enum Segment: String, CaseIterable, Identifiable {
        case members = "Členové"
        case rooms = "Místnosti"
        var id: String { rawValue }
    }

    @Environment(AppStore.self) private var store
    @State private var segment: Segment = .members
    @State private var isWide = false
    /// Landscape: the room open on the right, next to the room tiles.
    @State private var openRoom: UUID? = nil

    var body: some View {
        NavigationStack {
            Group {
                if isWide, let openRoom {
                    // Landscape with a room open: tiles move left, the room is on the right.
                    HStack(alignment: .top, spacing: 16) {
                        RoomsGrid(selection: $openRoom, columns: 2)
                            .containerRelativeFrame(.horizontal) { width, _ in width * 0.42 }
                        RoomDetailView(roomID: openRoom, ownBackground: false) {
                            withAnimation(.spring(duration: 0.35)) { self.openRoom = nil }
                        }
                        .id(openRoom)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                } else if isWide {
                    // Landscape: members on the left, rooms on the right.
                    HStack(alignment: .top, spacing: 24) {
                        // No own background in a column: it would end in the middle as a visible seam.
                        MembersView(ownBackground: false)
                            .containerRelativeFrame(.horizontal) { width, _ in width * 0.45 }
                        RoomsGrid(selection: $openRoom)
                    }
                } else {
                    switch segment {
                    case .members: MembersView(ownBackground: false)
                    case .rooms: RoomsGrid()
                    }
                }
            }
            .tracksWideLayout($isWide)
            .onChange(of: isWide) { _, wide in if !wide { openRoom = nil } }
            .animation(.spring(duration: 0.35), value: openRoom)
            .background(SeaBackground())
            .sceneHeader(store.household.name) {
                if !isWide {
                    Picker("Zobrazení", selection: $segment) {
                        ForEach(Segment.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { AddItemButton() } }
        }
    }
}

// MARK: - Rooms

struct RoomsGrid: View {
    @Environment(AppStore.self) private var store
    @State private var addingRoom = false
    @State private var reordering = false
    @State private var isWide = false
    @State private var showEmpty = false
    /// Landscape: tapping a tile opens the room next to the grid instead of pushing it.
    var selection: Binding<UUID?>? = nil
    /// Fixed number of columns (2 when the grid shares the screen with an open room).
    var columns: Int? = nil

    @ViewBuilder private func tile(_ room: Room) -> some View {
        if let selection {
            let isOpen = selection.wrappedValue == room.id
            Button { selection.wrappedValue = isOpen ? nil : room.id } label: {
                RoomTile(room: room)
                    .overlay(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                        .stroke(Theme.brand, lineWidth: isOpen ? 3 : 0))
            }
            .buttonStyle(.plain)
        } else {
            NavigationLink { RoomDetailView(roomID: room.id) } label: { RoomTile(room: room) }
                .buttonStyle(.plain)
        }
    }

    /// Rooms with at least one chore; the others wait behind "Prázdné místnosti".
    private func hasTasks(_ room: Room) -> Bool {
        store.planner.activeTasks.contains { $0.roomID == room.id }
    }

    var body: some View {
        let rooms = store.sortedRooms.filter { !$0.isChallenge }
        let used = rooms.filter(hasTasks)
        let empty = rooms.filter { !hasTasks($0) }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Two tiles per row upright, four on its side.
                // The seasonal challenge room: always first, full width.
                ForEach(store.sortedRooms.filter(\.isChallenge)) { room in
                    tile(room)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns ?? (isWide ? 4 : 2)),
                          spacing: 12) {
                    ForEach(showEmpty ? used + empty : used) { room in
                        tile(room)
                    }
                    if !empty.isEmpty {
                        Button { withAnimation { showEmpty.toggle() } } label: {
                            VStack(spacing: 8) {
                                Image(systemName: showEmpty ? "eye.slash" : "square.grid.2x2").font(.title2)
                                Text(showEmpty ? "Skrýt prázdné" : "Prázdné místnosti (\(empty.count))")
                                    .font(.subheadline)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity, minHeight: 110)
                            .foregroundStyle(Theme.muted)
                            .background(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                                .fill(Theme.card.opacity(0.6)))
                        }
                        .buttonStyle(.plain)
                    }
                    Button { addingRoom = true } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "plus").font(.title2)
                            Text("Přidat místnost").font(.subheadline)
                        }
                        .frame(maxWidth: .infinity, minHeight: 110)
                        .foregroundStyle(Theme.muted)
                        .background(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6])).foregroundStyle(Theme.muted.opacity(0.5)))
                    }
                    .buttonStyle(.plain)
                }
                SeasonalChoresCard()
            }
            .padding()
            .padding(.bottom, 80)
        }
        .drivesSceneHeader()
        .tracksWideLayout($isWide)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { reordering = true } label: { Image(systemName: "arrow.up.arrow.down") }
                    .accessibilityLabel("Seřadit místnosti")
                    .tint(Look.shared.sceneText)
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
        if room.isChallenge, let challenge = SeasonalChallenge.byID(room.challengeID) {
            ChallengeRoomTile(room: room, challenge: challenge)
        } else {
            ordinary
        }
    }

    @ViewBuilder private var ordinary: some View {
        let tasks = store.planner.activeTasks.filter { $0.roomID == room.id }
        let open = tasks.compactMap { store.planner.nextOpenOccurrence(of: $0.id) }
        let dueToday = open.filter { $0.effectiveDate <= store.today }.count
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                RoomIconBadge(room: room, size: 40)
                Spacer()
            }
            Text(room.name).font(.headline).lineLimit(1)
            Text(dueToday > 0 ? "Dnes \(dueToday) · celkem \(tasks.count)" : Czech.count(tasks.count, "úkol", "úkoly", "úkolů"))
                .font(.caption).foregroundStyle(Theme.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
        .glass(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// A seasonal challenge's temporary room: wide, in the season's colours, with its progress.
struct ChallengeRoomTile: View {
    @Environment(AppStore.self) private var store
    let room: Room
    let challenge: SeasonalChallenge

    var body: some View {
        let progress = SeasonalChallenge.progress(of: room, planner: store.planner)
        let daysLeft = room.endsOn.map { store.today.days(until: $0) } ?? 0
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text(challenge.emoji).font(.system(size: 34))
                Spacer()
                Text(daysLeft <= 0 ? "Dnes končí" : "Ještě \(Czech.count(daysLeft, "den", "dny", "dní"))")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(.white.opacity(0.14), in: Capsule())
            }
            Text("Sezónní výzva").font(.caption.weight(.semibold))
            Text(room.name).font(.headline).lineLimit(1)
            ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1)))
                .tint(.white)
            Text(progress.total > 0 && progress.done == progress.total
                 ? "Splněno! Bonus do akvárka 🐠" : "\(progress.done) z \(progress.total) hotovo")
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(.white)
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
        .background {
            RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                .fill(LinearGradient(colors: challenge.colors.map { Color(hex: $0).underWhite },
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .overlay(alignment: .bottomTrailing) {
            Image(systemName: challenge.symbol)
                .font(.system(size: 54))
                .foregroundStyle(.white.opacity(0.18))
                .padding(10)
                .accessibilityHidden(true)
        }
        .softShadow()
        .accessibilityElement(children: .combine)
    }
}

struct RoomOrderView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            NemoList {
                ForEach(store.sortedRooms.filter { !$0.isChallenge }) { room in
                    HStack(spacing: 12) {
                        RoomIconBadge(room: room, size: 30)
                        Text(room.name).foregroundStyle(.primary)
                    }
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
    /// Until an icon is tapped, the icon follows the room's name (Kuchyně → vidlička a nůž).
    @State private var pickedByHand = false

    static let symbols = ["house", "fork.knife", "sofa", "bed.double", "teddybear", "shower", "toilet", "door.left.hand.open",
                          "desktopcomputer", "wrench.and.screwdriver", "leaf", "car", "washer", "tshirt", "pawprint",
                          "dumbbell", "books.vertical", "stairs", "sun.max", "archivebox", "camera.macro"]

    var body: some View {
        NavigationStack {
            NemoForm {
                TextField("Název místnosti", text: $name, prompt: Theme.hint("Název místnosti"))
                    .onChange(of: name) { _, new in
                        if !pickedByHand, let suggested = RoomIcons.suggestedSymbol(for: new) { symbol = suggested }
                    }
                NemoSection("Ikona") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 12) {
                        ForEach(Self.symbols, id: \.self) { s in
                            Image(systemName: RoomIconBadge.filled(s))
                                .font(.title3)
                                .foregroundStyle(symbol == s ? .white : Color(hex: colorHex).readable)
                                .frame(width: 44, height: 44)
                                .background(symbol == s ? AnyShapeStyle(Color(hex: colorHex).gradient) : AnyShapeStyle(Color(hex: colorHex).opacity(0.12)),
                                            in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .onTapGesture { symbol = s; pickedByHand = true }
                                .accessibilityAddTraits(.isButton)
                        }
                    }
                }
                NemoSection("Barva") {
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
                if let r = existing {
                    name = r.name; symbol = r.symbolName; colorHex = r.colorHex
                    pickedByHand = r.symbolName != "house"
                }
            }
        }
    }
}

struct RoomDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let roomID: UUID
    /// False when shown beside the room tiles (HomeView draws the background).
    var ownBackground = true
    /// Set when shown beside the room tiles: closes the panel instead of going back.
    var onClose: (() -> Void)? = nil
    @State private var editing = false
    @State private var adding = false
    @State private var confirmDelete = false
    @State private var customizing: ChoreSuggestion?
    @State private var customizingAI: AIChoreIdea?

    var body: some View {
        if let room = store.room(roomID) {
            let tasks = store.planner.activeTasks.filter { $0.roomID == roomID }
                .sorted {
                    (store.planner.nextOpenOccurrence(of: $0.id)?.effectiveDate ?? .distantFuture)
                        < (store.planner.nextOpenOccurrence(of: $1.id)?.effectiveDate ?? .distantFuture)
                }
            NemoList(background: ownBackground) {
                Section {
                    if tasks.isEmpty {
                        ContentUnavailableView("Žádné úkoly", systemImage: room.symbolName,
                                               description: Text("Přidej první pravidelný úkol pro tuto místnost."))
                    }
                    ForEach(tasks) { task in
                        if let occ = store.planner.nextOpenOccurrence(of: task.id) {
                            VStack(alignment: .leading, spacing: 4) {
                                TaskRow(occurrence: occ, showDate: true, showRoom: false, showIcon: false)
                                HStack(spacing: 6) {
                                    if let rule = task.recurrence {
                                        Text(ChoreInterval(rule: rule).czech)
                                    }
                                    if let last = store.planner.lastCompletion(of: task.id) {
                                        Text("· naposledy \(CzechFormat.ago(LocalDate(date: last.closedAt ?? Date()), today: store.today))")
                                    }
                                }
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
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
                RoomPhotoSection(room: room, existing: tasks.map(\.title), customizing: $customizingAI)
                AIRoomSuggestionsSection(room: room, existing: tasks.map(\.title), customizing: $customizingAI)
                let existing = Set(tasks.map { $0.title.lowercased() })
                let suggestions = ChoreSuggestion.forRoom(named: room.name).filter { !existing.contains($0.title.lowercased()) }
                if !suggestions.isEmpty {
                    Section {
                        ForEach(suggestions) { suggestion in
                            HStack {
                                Button { customizing = suggestion } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(suggestion.title).foregroundStyle(.primary)
                                        Text(suggestion.czechInterval).font(.caption).foregroundStyle(Theme.muted)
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
                        Text("Navrhované úkoly").foregroundStyle(Theme.muted)
                    } footer: {
                        Text("Plus přidá úkol hned (začíná dnes). Klepnutím na název ho nejdřív upravíš, třeba kdy se dělal naposledy nebo kdo ho má na starost.").foregroundStyle(Theme.muted)
                    }
                }
            }
            .contentMargins(.bottom, 90, for: .scrollContent)
            .navigationTitle(room.name)
            .toolbar {
                if let onClose {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(action: onClose) { Image(systemName: "xmark.circle.fill") }
                            .accessibilityLabel("Zavřít místnost")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { editing = true } label: { Label("Upravit místnost", systemImage: "pencil") }
                        Button(role: .destructive) { confirmDelete = true } label: { Label("Smazat místnost", systemImage: "trash") }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
            }
            .sheet(isPresented: $editing) { RoomFormView(existing: room) }
            .sheet(isPresented: $adding) { TaskFormView(mode: .new(.home, roomID: roomID)) }
            .sheet(item: $customizing) { suggestion in
                TaskFormView(mode: .new(.home, roomID: roomID, title: suggestion.title, interval: suggestion.interval))
            }
            .sheet(item: $customizingAI) { idea in
                TaskFormView(mode: .new(.home, roomID: roomID, title: idea.title, interval: idea.interval))
            }
            .confirmationDialog("Smazat místnost \(room.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Smazat, úkoly přesunout do Koše", role: .destructive) {
                    store.deleteRoom(room)
                    if let onClose { onClose() } else { dismiss() }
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
    @AppStorage(AppFeature.occasions.key) private var occasionsOn = true
    /// False inside HomeView, which already draws the sea behind everything.
    var ownBackground = true
    @State private var showOccasions = false
    @State private var showInvite = false
    /// Sections (member id, or nil for "Kdokoli") that also show the coming days.
    @State private var showingFuture: Set<UUID?> = []

    /// Kdokoli first, then you, then everyone else.
    private var orderedMembers: [HouseholdMember] {
        store.activeMembers.filter { store.isMe($0) } + store.activeMembers.filter { !store.isMe($0) }
    }

    var body: some View {
        let today = store.today
        // Today's open tasks plus anything overdue; the future only on request.
        let open = store.planner.liveOccurrences
            .filter { $0.isOpen && !$0.isUndated }
            .sorted { $0.effectiveDate < $1.effectiveDate }
        List {
            Section {
                Text("Co je dnes potřeba a kdo to má na starosti")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .listRowInsets(EdgeInsets(top: 0, leading: 6, bottom: 0, trailing: 6))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            if let fish = store.fishForMe.first {
                Section {
                    ReceivedFishRow(nudge: fish).cardRow(.single)
                }
            }
            memberSection(key: nil, tasks: open.filter {
                guard let task = store.task(for: $0) else { return false }
                return task.kind == .home && task.assigneeIDs.isEmpty
            }, today: today) {
                Image(systemName: "person.2.fill")
                    .font(.footnote)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 36, height: 36)
                    .background(Theme.inset, in: Circle())
                Text("Kdokoli").font(.serif(26)).foregroundStyle(Theme.text)
            }
            ForEach(orderedMembers) { member in
                memberSection(key: member.id, tasks: open.filter { store.task(for: $0)?.isAssigned(to: member.id) == true },
                              today: today) {
                    MemberAvatar(member: member, size: 36)
                    Text(member.displayName + (store.isMe(member) ? " (ty)" : "")).font(.serif(26)).foregroundStyle(Theme.text)
                        .lineLimit(1).minimumScaleFactor(0.75).layoutPriority(1)
                    if !store.isMe(member) { FishMenu(member: member) }
                }
            }
            Section {
                // Buttons + navigationDestination: a plain NavigationLink here didn't react to taps.
                HStack(spacing: 10) {
                    if occasionsOn {
                        Button { showOccasions = true } label: { LinkTile(title: "Narozeniny a výročí", symbol: "gift") }
                    }
                    Button { showInvite = true } label: { LinkTile(title: "Pozvat do domácnosti", symbol: "person.badge.plus") }
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
        }
        .contentMargins(.top, 4, for: .scrollContent)
        // Enough to scroll the last row clear of the tab bar.
        .contentMargins(.bottom, 90, for: .scrollContent)
        .nemoListStyle(background: ownBackground, rowHeight: 8)
        .listSectionSpacing(14)
        .drivesSceneHeader()
        .navigationDestination(isPresented: $showOccasions) { OccasionsView() }
        .navigationDestination(isPresented: $showInvite) { HouseholdSettingsView() }
    }
}

/// A small glass button at the end of the page.
private struct LinkTile: View {
    let title: String
    let symbol: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).foregroundStyle(Theme.accent)
            Text(title).foregroundStyle(Theme.text).multilineTextAlignment(.leading)
        }
        .font(.subheadline)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: 56)
        .glass(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .contentShape(Rectangle())
    }
}

extension MembersView {
    @ViewBuilder
    fileprivate func memberSection<Header: View>(key: UUID?, tasks: [TaskOccurrence], today: LocalDate,
                                                 @ViewBuilder header: () -> Header) -> some View {
        let todays = tasks.filter { $0.effectiveDate <= today }
        let future = tasks.filter { $0.effectiveDate > today }
        let expanded = showingFuture.contains(key)
        // One line per person; only real tasks take more room.
        Section {
            HStack(spacing: 10) {
                header()
                Spacer(minLength: 4)
                if !todays.isEmpty {
                    Text("\(todays.count)")
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Theme.onSelected)
                        .frame(minWidth: 26, minHeight: 26)
                        .background(Theme.selected, in: Capsule())
                        .accessibilityLabel(Czech.count(todays.count, "úkol dnes", "úkoly dnes", "úkolů dnes"))
                } else {
                    // Shorter, or nothing at all, before it would cut off the name or end in dots.
                    ViewThatFits(in: .horizontal) {
                        Text("Dnes volno")
                        Text("Volno")
                        Color.clear.frame(width: 0, height: 0)
                    }
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                }
                Button {
                    withAnimation {
                        if expanded { showingFuture.remove(key) } else { showingFuture.insert(key) }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.bold))
                            .rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                    .font(.subheadline)
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
                    .glass(Theme.card, in: Capsule(), lift: false)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(expanded ? "Skrýt další dny" : "Zobrazit další dny")
            }
            .cardRow(todays.isEmpty && !expanded ? .single : .title)
            if !todays.isEmpty || expanded {
                ForEach(todays) { TaskRow(occurrence: $0, showDate: $0.effectiveDate != today).frame(minHeight: Theme.rowHeight).cardRow(.row) }
                if expanded {
                    Text("Další dny").font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted).cardRow(.plain)
                    ForEach(future) { TaskRow(occurrence: $0, showDate: true).frame(minHeight: Theme.rowHeight).cardRow(.row) }
                    if future.isEmpty { EmptyHint(text: "Ani v dalších dnech nic není").frame(minHeight: Theme.rowHeight).cardRow(.row) }
                }
                CardBottom()
            }
        }
    }
}

/// "🐠" next to a member: send them a smiling or a frowning fish.
struct FishMenu: View {
    @Environment(AppStore.self) private var store
    let member: HouseholdMember

    var body: some View {
        Menu {
            ForEach(FishNudge.Mood.allCases, id: \.self) { mood in
                Button("\(mood.emoji) \(mood.czechName)") { store.sendFish(mood, to: member) }
            }
        } label: {
            Text("🐠")
                .font(.title3)
                .padding(.horizontal, 10)
                .padding(.vertical, 2)
                .background(Theme.inset, in: Capsule())
        }
        .accessibilityLabel("Poslat rybičku: \(member.displayName)")
        .textCase(nil)
    }
}

/// The newest fish someone sent you.
struct ReceivedFishRow: View {
    @Environment(AppStore.self) private var store
    let nudge: FishNudge

    var body: some View {
        let from = store.member(nudge.from)
        HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                Text("🐠").font(.system(size: 34))
                    .rotationEffect(.degrees(nudge.mood == .grumpy ? 8 : -8))
                Text(nudge.mood.emoji).font(.body).offset(x: 6, y: 4)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("\(from?.displayName ?? "Někdo") ti \(from?.past("poslal") ?? "poslal") \(nudge.mood.czechAccusative)").font(.subheadline.weight(.semibold))
                Text(nudge.sentAt.formatted(.relative(presentation: .named))).font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
        }
    }
}
