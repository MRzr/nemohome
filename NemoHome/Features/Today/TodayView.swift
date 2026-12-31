import SwiftUI
import NemoCore

/// The three kinds of things on Today, always in this order (her rule).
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

    /// Her pick, the same as in the widget: 🌿 návyky, 🏡 domov, 📝 připomínky.
    var emoji: String {
        switch self {
        case .habits: return "🌿"
        case .home: return "🏡"
        case .personal: return "📝"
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

/// How the day's list is sorted inside each section (Návyky, Domov, Připomínky always in this order).
enum TodaySort: String, CaseIterable, Identifiable {
    case together = "Podle času"
    case alphabet = "Abecedně"
    case person = "Podle osob"
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .together: return "clock"
        case .alphabet: return "textformat"
        case .person: return "person.2"
        }
    }
}

/// One line in the day's list.
enum DayEntry: Identifiable {
    /// The day is the one its check-in belongs to (earlier than today for a habit left undone).
    case habit(Habit, LocalDate)
    case task(TaskOccurrence)
    /// A future date of a repeating task that isn't planned as an occurrence yet.
    case projected(TaskItem, LocalDate)

    var id: String {
        switch self {
        case .habit(let h, _): return "h-\(h.id)"
        case .task(let o): return "t-\(o.id)"
        case .projected(let t, let d): return "p-\(t.id)-\(d)"
        }
    }
}

struct TodayView: View {
    @Environment(AppStore.self) private var store
    var openShopping: () -> Void = {}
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
    @AppStorage(AppFeature.cleaner.key) private var cleanerOn = true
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

    /// Her rule: Návyky, Domov and Připomínky, always in this order; sorting and the person filter on top.
    @ViewBuilder private func daySections(entries: [DayEntry], visible: [DayEntry]) -> some View {
        Section {
            controls
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                .listRowBackground(Color.clear)
        } header: {
            listHeader
        }
        if visible.isEmpty {
            Section { EmptyHint(text: emptyText(entries), symbol: "sun.max") }
        }
        ForEach(TodaySection.allCases) { group in
            let items = sorted(visible.filter { section(of: $0) == group })
            if !items.isEmpty {
                Section {
                    ForEach(items) { row($0) }
                } header: {
                    Label { Text(group.title) } icon: { Text(group.emoji) }
                        .foregroundStyle(group.color)
                        .font(.subheadline.weight(.semibold))
                        .textCase(nil)
                }
            }
            // Her wish: right under the household chores. It has no dates, so only on today.
            if group == .home && cleanerOn && selected == store.today {
                CleanerSection()
            }
        }
    }

    /// Sorting (time / A–Z / by person) and whose tasks to show, right above the list.
    private var controls: some View {
        HStack(spacing: 8) {
            Menu {
                Picker("Řazení", selection: $sort) {
                    ForEach(TodaySort.allCases) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
                }
                Toggle(isOn: $showDone) { Label("Zobrazit splněné", systemImage: "checkmark.circle") }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.up.arrow.down")
                    Text(sort.rawValue)
                    Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(Theme.personal.opacity(0.15), in: Capsule())
                .foregroundStyle(Theme.personal)
            }
            .accessibilityLabel("Řazení")
            if store.activeMembers.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        personChip("Všichni", tag: "all")
                        personChip("\(store.me.avatarEmoji) Já", tag: "me")
                        ForEach(store.activeMembers.filter { !store.myMemberIDs.contains($0.id) }) { member in
                            personChip("\(member.avatarEmoji) \(member.displayName)", tag: member.id.uuidString)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func personChip(_ title: String, tag: String) -> some View {
        let on = person == tag
        return Button { person = tag } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(on ? Theme.home : Theme.home.opacity(0.12), in: Capsule())
                .foregroundStyle(on ? Color.white : Theme.home)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// "Podle osob": mine first, then the others in the household's order, chores for anyone last.
    private func ownerRank(_ entry: DayEntry) -> Int {
        guard let task = task(of: entry) else { return 0 }
        if task.assigneeIDs.isEmpty { return task.kind == .home ? 1000 : 0 }
        if !store.myMemberIDs.isDisjoint(with: task.assigneeIDs) { return 0 }
        let order = store.activeMembers.map(\.id)
        return 1 + (task.assigneeIDs.compactMap { order.firstIndex(of: $0) }.min() ?? 900)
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
            Text(section.emoji)
                .font(.callout)
                .frame(width: 22, height: 22)
            Text(text).font(.body.weight(.medium))
        }
    }

    /// What is still open today (overdue and undated reminders included).
    private var todayCounts: (habits: Int, home: Int, personal: Int) {
        let open = allEntries(for: store.today).filter { !isClosed($0) && isMine($0) }
        return (open.filter { section(of: $0) == .habits }.count,
                open.filter { section(of: $0) == .home }.count,
                open.filter { section(of: $0) == .personal }.count)
    }

    private var listHeader: some View {
        HStack {
            Text(selected == store.today ? "Dnes" : CzechFormat.weekdayAndDate(selected))
                .font(.subheadline.weight(.semibold))
            Spacer()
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
        case .habit(let habit, let day):
            HabitRow(habit: habit, day: day, isMoved: day < selected)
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

    private func allEntries(for day: LocalDate) -> [DayEntry] {
        let today = store.today
        var result: [DayEntry] = []

        // Habits
        let habits = day <= today
            ? store.habits(on: day)
            : store.activeHabits.filter { !$0.isPausedNow && !$0.recurrence.isQuota
                && RecurrenceEngine.isScheduled(day, rule: $0.recurrence) }.map { (habit: $0, day: day) }
        result += habits.map { DayEntry.habit($0.habit, $0.day) }

        // Tasks for the day; whatever was left undone earlier is on today
        let occurrences = store.planner.shownOccurrences(on: day, today: today)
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

    private func isClosed(_ entry: DayEntry) -> Bool {
        switch entry {
        case .habit(let h, let day):
            let status = store.habitStatus(h, on: day)
            return status == .done || status == .skipped
        case .task(let occ): return !occ.isOpen
        case .projected: return false
        }
    }

    private func title(of entry: DayEntry) -> String {
        switch entry {
        case .habit(let h, _): return h.name
        case .task(let occ): return store.title(of: occ)
        case .projected(let t, _): return t.title
        }
    }

    /// Minutes since midnight used for "Vše dohromady": morning habits first, evening habits last,
    /// tasks at their time (untimed ones around noon), overdue at the very top.
    private func timeKey(_ entry: DayEntry) -> Int {
        switch entry {
        case .habit(let h, _): return h.timing == .evening ? 20 * 60 : 6 * 60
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
            if sort == .person {
                let pa = ownerRank(a), pb = ownerRank(b)
                if pa != pb { return pa < pb }
            }
            // Household chores are grouped by room (in the room order from Domov).
            if sort != .alphabet, let ra = roomIndex(a), let rb = roomIndex(b), ra != rb { return ra < rb }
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
