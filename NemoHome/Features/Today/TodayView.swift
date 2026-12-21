import SwiftUI
import NemoCore

/// The three kinds of things on Today. Their order (for "Podle kategorií") is set in Settings.
enum TodaySection: String, CaseIterable, Identifiable {
    case habits, home, personal
    var id: String { rawValue }

    var title: String {
        switch self {
        case .habits: return "Návyky"
        case .home: return "Domov"
        case .personal: return "Připomínky"
        }
    }

    var symbol: String {
        switch self {
        case .habits: return "leaf.fill"
        case .home: return "house.fill"
        case .personal: return "checklist"
        }
    }

    var color: Color {
        switch self {
        case .habits: return Theme.habit
        case .home: return Theme.home
        case .personal: return Theme.personal
        }
    }

    static let defaultOrder = "habits,home,personal"

    /// Parses the stored order; sections missing from it are appended, unknown names ignored.
    static func order(from stored: String) -> [TodaySection] {
        var result = stored.split(separator: ",").compactMap { TodaySection(rawValue: String($0)) }
        for s in allCases where !result.contains(s) { result.append(s) }
        return result
    }

    static func store(_ order: [TodaySection]) -> String {
        order.map(\.rawValue).joined(separator: ",")
    }
}

/// How the day's list is sorted.
enum TodaySort: String, CaseIterable, Identifiable {
    case together = "Vše dohromady"
    case alphabet = "Abecedně"
    case category = "Podle kategorií"
    case person = "Podle osob"
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .together: return "clock"
        case .alphabet: return "textformat"
        case .category: return "square.stack.3d.up"
        case .person: return "person.2"
        }
    }
}

/// One line in the day's list.
enum DayEntry: Identifiable {
    case habit(Habit)
    case task(TaskOccurrence)
    /// A future date of a repeating task that isn't planned as an occurrence yet.
    case projected(TaskItem, LocalDate)

    var id: String {
        switch self {
        case .habit(let h): return "h-\(h.id)"
        case .task(let o): return "t-\(o.id)"
        case .projected(let t, let d): return "p-\(t.id)-\(d)"
        }
    }
}

struct TodayView: View {
    @Environment(AppStore.self) private var store
    var openShopping: () -> Void = {}
    @AppStorage("todayOrder", store: .shared) private var orderString = TodaySection.defaultOrder
    @AppStorage("todaySort") private var sort: TodaySort = .together
    @AppStorage("todayShowDone") private var showDone = true
    /// Whose household tasks Today shows: "all", "me" (mine + anyone's) or a member's id.
    @AppStorage("todayPerson") private var person = "all"
    @AppStorage(AppFeature.shopping.key) private var shoppingOn = true
    @AppStorage(AppFeature.occasions.key) private var occasionsOn = true
    @AppStorage(AppFeature.challenges.key) private var challengesOn = true
    @AppStorage(AppFeature.tips.key) private var tipsOn = true
    @AppStorage(AppFeature.weeklyReport.key) private var weeklyOn = true
    @AppStorage(AppFeature.goals.key) private var goalsOn = true
    @State private var selected: LocalDate = .today()
    @State private var showSettings = false
    @State private var showSearch = false
    @State private var isWide = false

    /// "1 položka", "3 položky", "5 položek".
    static func itemsPhrase(_ n: Int) -> String {
        switch n {
        case 1: return "je 1 položka"
        case 2...4: return "jsou \(n) položky"
        default: return "je \(n) položek"
        }
    }

    @ViewBuilder private var topSections: some View {
        Section {
            header
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        }
        let toBuy = store.shopping.filter(\.isOnList).count
        if toBuy > 0 && shoppingOn {
            Section {
                Button(action: openShopping) {
                    HStack(spacing: 10) {
                        Image(systemName: "cart.fill").foregroundStyle(Theme.brand)
                        Text("V nákupním seznamu \(Self.itemsPhrase(toBuy))")
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Otevře nákupní seznam")
            }
        }
        let soon = Occasions.upcoming(store.occasions, today: store.today)
        if !soon.isEmpty && occasionsOn {
            Section { OccasionsSoonCard(soon: soon) }
        }
        let dueGoals = goalsOn ? Goals.due(store.visibleGoals, today: store.today) : []
        if !dueGoals.isEmpty {
            Section { GoalsDueCard(goals: dueGoals) }
        }
        if weeklyOn && store.showsWeeklyReport {
            Section { WeeklyReportCard(report: store.weeklyReport) { store.closeWeeklyReport() } }
        }
        if challengesOn, let challenge = store.seasonalChallenge {
            Section { SeasonalChallengeCard(challenge: challenge) }
        }
        if tipsOn, let tip = store.frequencySuggestions.first {
            Section { FrequencyTipCard(suggestion: tip) }
        }
        Section { CalendarPicker(selected: $selected) }
    }

    @ViewBuilder private func daySections(entries: [DayEntry], visible: [DayEntry]) -> some View {
        switch sort {
        case .together, .alphabet:
            Section {
                if visible.isEmpty { EmptyHint(text: emptyText(entries), symbol: "sun.max") }
                ForEach(sorted(visible)) { row($0) }
            } header: {
                listHeader
            }
        case .category:
            let groups = TodaySection.order(from: orderString)
            if visible.isEmpty {
                Section { EmptyHint(text: emptyText(entries), symbol: "sun.max") } header: { listHeader }
            }
            ForEach(groups) { group in
                let items = sorted(visible.filter { section(of: $0) == group })
                if !items.isEmpty {
                    Section {
                        ForEach(items) { row($0) }
                    } header: {
                        Label(group.title, systemImage: group.symbol)
                            .foregroundStyle(group.color)
                            .font(.subheadline.weight(.semibold))
                            .textCase(nil)
                    }
                }
            }
        case .person:
            if visible.isEmpty {
                Section { EmptyHint(text: emptyText(entries), symbol: "sun.max") } header: { listHeader }
            }
            ForEach(personGroups(visible), id: \.key) { group in
                Section {
                    ForEach(sorted(group.items)) { row($0) }
                } header: {
                    Text(group.title)
                        .foregroundStyle(Theme.home)
                        .font(.subheadline.weight(.semibold))
                        .textCase(nil)
                }
            }
        }
    }

    /// "Podle osob": me first, then the others, then chores anyone can do. A chore shared by two
    /// people shows under both; habits and my own reminders are mine, a reminder for someone else
    /// (a check-up) is theirs.
    private func personGroups(_ items: [DayEntry]) -> [(key: String, title: String, items: [DayEntry])] {
        let myIDs = store.myMemberIDs
        func owners(_ entry: DayEntry) -> [UUID]? {
            guard let task = task(of: entry) else { return [store.me.id] }
            if task.assigneeIDs.isEmpty { return task.kind == .home ? nil : [store.me.id] }
            // My namesake profiles (from before joining the household) are me too.
            return task.assigneeIDs.map { myIDs.contains($0) ? store.me.id : $0 }
        }
        let members = [store.me] + store.activeMembers.filter { !myIDs.contains($0.id) }
        let known = Set(members.map(\.id))
        var groups: [(key: String, title: String, items: [DayEntry])] = members.map { member in
            let theirs = items.filter { owners($0)?.contains(member.id) == true }
            let name = member.id == store.me.id ? "\(member.displayName) (já)" : member.displayName
            return (member.id.uuidString, "\(member.avatarEmoji) \(name)", theirs)
        }
        groups.append(("anyone", "🙌 Kdokoli", items.filter { owners($0) == nil }))
        // Nothing may vanish: a task for a profile not listed above still shows.
        let rest = items.filter { entry in owners(entry).map { $0.allSatisfy { !known.contains($0) } } ?? false }
        groups.append(("others", "👥 Ostatní", rest))
        return groups.filter { !$0.items.isEmpty }
    }

    private func task(of entry: DayEntry) -> TaskItem? {
        switch entry {
        case .habit: return nil
        case .task(let occ): return store.task(for: occ)
        case .projected(let t, _): return t
        }
    }

    var body: some View {
        let entries = entries(for: selected)
        let visible = showDone ? entries : entries.filter { !isClosed($0) }
        NavigationStack {
            Group {
                if isWide {
                    // Landscape: greeting and calendar on the left, the day's list on the right.
                    HStack(alignment: .top, spacing: 24) {
                        List { topSections }
                            .nemoListStyle(background: false)
                            .containerRelativeFrame(.horizontal) { width, _ in width * 0.42 }
                        List { daySections(entries: entries, visible: visible) }
                            .contentMargins(.bottom, 90, for: .scrollContent)
                            .nemoListStyle(background: false)
                    }
                    .background(SeaBackground())
                } else {
                    List {
                        topSections
                        daySections(entries: entries, visible: visible)
                    }
                    .contentMargins(.bottom, 90, for: .scrollContent)
                    .nemoListStyle()
                }
            }
            .tracksWideLayout($isWide)
            .navigationTitle("Dnes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSearch = true } label: { Image(systemName: "magnifyingglass") }
                        .accessibilityLabel("Hledat")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Menu {
                        Picker("Řazení", selection: $sort) {
                            ForEach(TodaySort.allCases) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
                        }
                        Toggle(isOn: $showDone) { Label("Zobrazit splněné", systemImage: "checkmark.circle") }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down.circle")
                    }
                    .accessibilityLabel("Řazení")
                    Button { showSettings = true } label: {
                        MemberAvatar(member: store.me, size: 30)
                    }
                    .accessibilityLabel("Nastavení")
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showSearch) { SearchView() }
            .onChange(of: store.today) { old, new in
                if selected == old { selected = new }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        let left = todayCounts
        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(greetingTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(CzechFormat.weekdayAndDate(store.today))
                    .font(.title2.bold())
                Text(Whimsy.lineOfTheDay(store.today.year * 400 + store.today.month * 31 + store.today.day))
                    .font(.footnote.italic())
                    .foregroundStyle(.secondary)
                if left.habits + left.home + left.personal == 0 {
                    Text("Dnes už tě nic nečeká. Užij si den! 🎉")
                        .foregroundStyle(.secondary)
                } else {
                    Text("Dnes tě čeká:")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 5) {
                        if left.habits > 0 {
                            countLine(Czech.count(left.habits, "návyk", "návyky", "návyků"), .habits)
                        }
                        if left.home > 0 {
                            countLine(Czech.count(left.home, "úkol doma", "úkoly doma", "úkolů doma"), .home)
                        }
                        if left.personal > 0 {
                            countLine(Czech.count(left.personal, "připomínka", "připomínky", "připomínek"), .personal)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            SwimmingFish(size: 112)
                .padding(.top, 8)
        }
        .padding(18)
        .padding(.bottom, 6)
        .background {
            ZStack(alignment: .bottom) {
                Theme.greeting
                WaveShape()
                    .fill(Theme.sea.opacity(0.12))
                    .frame(height: 22)
                WaveShape(amplitude: 4, waves: 2)
                    .fill(Theme.home.opacity(0.10))
                    .frame(height: 14)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        }
        .softShadow(Theme.brand)
    }

    private var greetingTitle: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let name = store.me.displayName
        switch hour {
        case 5..<10: return "Dobré ráno, \(name) ☀️"
        case 10..<18: return "Ahoj, \(name) 👋"
        default: return "Dobrý večer, \(name) 🌙"
        }
    }

    private func countLine(_ text: String, _ section: TodaySection) -> some View {
        HStack(spacing: 8) {
            Image(systemName: section.symbol)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(section.color, in: Circle())
            Text(text).font(.body.weight(.medium))
        }
    }

    /// What is still open today (overdue and undated reminders included).
    private var todayCounts: (habits: Int, home: Int, personal: Int) {
        let open = allEntries(for: store.today).filter { !isClosed($0, on: store.today) && isMine($0) }
        return (open.filter { section(of: $0) == .habits }.count,
                open.filter { section(of: $0) == .home }.count,
                open.filter { section(of: $0) == .personal }.count)
    }

    private var listHeader: some View {
        HStack {
            Text(selected == store.today ? "Dnes" : CzechFormat.weekdayAndDate(selected))
                .font(.subheadline.weight(.semibold))
            Spacer()
            if store.members.count > 1 { personMenu }
        }
        .textCase(nil)
    }

    private func emptyText(_ all: [DayEntry]) -> String {
        all.isEmpty ? "Na tento den nic naplánováno 🐚"
            : Whimsy.emptyDone[(selected.day + selected.month) % Whimsy.emptyDone.count]
    }

    // MARK: - Rows

    @ViewBuilder
    private func row(_ entry: DayEntry) -> some View {
        switch entry {
        case .habit(let habit):
            HabitRow(habit: habit, day: selected)
        case .task(let occ):
            TaskRow(occurrence: occ, showDate: occ.isUndated || occ.effectiveDate != selected)
                .draggable(occ.id.uuidString)
        case .projected(let task, _):
            NavigationLink { TaskDetailView(taskID: task.id) } label: {
                HStack(spacing: 10) {
                    Image(systemName: "circle.dashed").font(.title2).foregroundStyle(Theme.color(for: task.kind))
                    TaskIcon(task: task)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(task.title)
                        Chip(text: "Naplánováno podle opakování", symbol: "repeat")
                    }
                }
            }
        }
    }

    // MARK: - Data

    private func entries(for day: LocalDate) -> [DayEntry] {
        allEntries(for: day).filter(shownForPerson)
    }

    /// Household chores are filtered by the chosen person; habits and my reminders are mine.
    /// A reminder for someone else (a check-up "Bára – objednat …") never shows on my Today.
    private func shownForPerson(_ entry: DayEntry) -> Bool {
        let myIDs = store.myMemberIDs
        guard case .habit = entry else {
            guard let task = task(of: entry) else { return true }
            if task.kind != .home {
                let mine = task.assigneeIDs.isEmpty || !myIDs.isDisjoint(with: task.assigneeIDs)
                return mine && (person == "all" || person == "me")
            }
            if person == "all" || task.assigneeIDs.isEmpty { return true }
            if person == "me" { return !myIDs.isDisjoint(with: task.assigneeIDs) }
            guard let id = UUID(uuidString: person) else { return true }
            return task.isAssigned(to: id)
        }
        return person == "all" || person == "me"
    }

    /// Mine for the counts at the top: household chores of someone else don't count.
    private func isMine(_ entry: DayEntry) -> Bool {
        guard let task = task(of: entry), !task.assigneeIDs.isEmpty else { return true }
        return !store.myMemberIDs.isDisjoint(with: task.assigneeIDs)
    }

    private var personTitle: String {
        switch person {
        case "all": return "Všech"
        case "me": return "Moje"
        default:
            return UUID(uuidString: person).flatMap { store.member($0) }?.displayName ?? "Všech"
        }
    }

    private var personMenu: some View {
        Menu {
            Picker("Čí úkoly", selection: $person) {
                Label("Všech", systemImage: "person.3").tag("all")
                Label("Moje (a kohokoli)", systemImage: "person").tag("me")
                ForEach(store.activeMembers.filter { !store.myMemberIDs.contains($0.id) }) { member in
                    Text("\(member.avatarEmoji) \(member.displayName)").tag(member.id.uuidString)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "person.2.fill")
                Text("Úkoly: \(personTitle)")
                Image(systemName: "chevron.down").font(.caption2.weight(.bold))
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Theme.home.opacity(0.15), in: Capsule())
            .foregroundStyle(Theme.home)
        }
        .accessibilityLabel("Čí úkoly zobrazit")
    }

    private func allEntries(for day: LocalDate) -> [DayEntry] {
        let today = store.today
        var result: [DayEntry] = []

        // Habits
        let habits = day <= today
            ? store.habits(on: day)
            : store.activeHabits.filter { !$0.isPausedNow && !$0.recurrence.isQuota
                && RecurrenceEngine.isScheduled(day, rule: $0.recurrence) }
        result += habits.map(DayEntry.habit)

        // Tasks planned for the day
        var occurrences = store.planner.openOccurrences(on: day) + store.planner.closedOccurrences(on: day)
        if day == today {
            occurrences += store.overdue + store.undated
        }
        var seen = Set<UUID>()
        occurrences = occurrences.filter { seen.insert($0.id).inserted }
        result += occurrences.map(DayEntry.task)

        // Future dates of repeating tasks that aren't planned yet
        if day > today {
            let planned = Set(occurrences.map(\.taskID))
            for task in store.planner.activeTasks where task.isRecurring && !planned.contains(task.id) {
                if store.planner.projectedDates(of: task.id, through: day).contains(day) {
                    result.append(.projected(task, day))
                }
            }
        }
        return result
    }

    private func section(of entry: DayEntry) -> TodaySection {
        switch entry {
        case .habit: return .habits
        case .task(let occ): return store.task(for: occ)?.kind == .home ? .home : .personal
        case .projected(let task, _): return task.kind == .home ? .home : .personal
        }
    }

    private func isClosed(_ entry: DayEntry, on day: LocalDate? = nil) -> Bool {
        switch entry {
        case .habit(let h):
            let status = store.habitStatus(h, on: day ?? selected)
            return status == .done || status == .skipped
        case .task(let occ): return !occ.isOpen
        case .projected: return false
        }
    }

    private func title(of entry: DayEntry) -> String {
        switch entry {
        case .habit(let h): return h.name
        case .task(let occ): return store.title(of: occ)
        case .projected(let t, _): return t.title
        }
    }

    /// Minutes since midnight used for "Vše dohromady": morning habits first, evening habits last,
    /// tasks at their time (untimed ones around noon), overdue at the very top.
    private func timeKey(_ entry: DayEntry) -> Int {
        switch entry {
        case .habit(let h): return h.timing == .evening ? 20 * 60 : 6 * 60
        case .task(let occ):
            if occ.isOverdue(today: store.today) { return -1 }
            if let t = occ.overrideTime ?? store.task(for: occ)?.dueTime { return t.hour * 60 + t.minute }
            return occ.isUndated ? 13 * 60 : 12 * 60
        case .projected: return 12 * 60 + 1
        }
    }

    private func roomIndex(_ entry: DayEntry) -> Int? {
        let task: TaskItem?
        switch entry {
        case .habit: return nil
        case .task(let occ): task = store.task(for: occ)
        case .projected(let t, _): task = t
        }
        guard let task, task.kind == .home else { return nil }
        return store.room(task.roomID)?.sortIndex ?? Int.max
    }

    private func sorted(_ items: [DayEntry]) -> [DayEntry] {
        items.sorted { a, b in
            let ca = isClosed(a), cb = isClosed(b)
            if ca != cb { return !ca }
            // Household chores are grouped by room (in the room order from Domov).
            if sort == .category, let ra = roomIndex(a), let rb = roomIndex(b), ra != rb { return ra < rb }
            if sort != .alphabet {
                let ka = timeKey(a), kb = timeKey(b)
                if ka != kb { return ka < kb }
            }
            return title(of: a).localizedCompare(title(of: b)) == .orderedAscending
        }
    }
}

/// Finds tasks across reminders and household chores.
struct SearchView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                let results = store.search(query)
                if !query.isEmpty && results.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
                ForEach(results) { task in
                    NavigationLink {
                        TaskDetailView(taskID: task.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(task.title)
                            HStack(spacing: 6) {
                                if let room = store.room(task.roomID) {
                                    Chip(text: room.name, symbol: room.symbolName, color: Color(hex: room.colorHex))
                                }
                                if let last = store.planner.lastCompletion(of: task.id) {
                                    Chip(text: "Naposledy " + CzechFormat.ago(last.effectiveDate, today: store.today))
                                }
                                if let next = store.planner.nextOpenOccurrence(of: task.id), !next.isUndated {
                                    Chip(text: CzechFormat.relative(next.effectiveDate, today: store.today), symbol: "calendar")
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Např. pračka")
            .navigationTitle("Hledat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { dismiss() } }
            }
        }
    }
}
