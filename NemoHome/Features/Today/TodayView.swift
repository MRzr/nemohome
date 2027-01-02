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
    @AppStorage(AppFeature.goalSteps.key) private var goalStepsOn = true
    @AppStorage(AppFeature.goalLookback.key) private var lookbackOn = true
    @AppStorage(AppFeature.cleaner.key) private var cleanerOn = true
    @State private var selected: LocalDate = .today()
    @State private var showSettings = false
    @State private var showSearch = false
    /// Kept here, not in the cards: a card disappears once its step is done or its note written.
    @State private var openGoal: Goal? = nil
    @State private var lookingBack: LookbackSpan? = nil
    /// Said outright once the scene is gone: with nothing set the bar stayed in the scene's colours.
    @Environment(\.colorScheme) private var scheme
    @State private var isWide = false
    @State private var hero = HeroState()
    @State private var nemo = NemoTaps()
    /// False once the list is scrolled past the scene; the navigation bar then gets its usual background.
    @State private var heroVisible = true

    /// Space between the cards on Dnes (her wish: clearly apart).
    private static let sectionGap: CGFloat = 26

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
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        }
        let toBuy = store.shopping.filter(\.isOnList).count
        if toBuy > 0 && shoppingOn {
            Section {
                Button(action: openShopping) {
                    HStack(spacing: 10) {
                        Image(systemName: "cart").foregroundStyle(Theme.accent)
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
                .cardRow(.single)
            }
        }
        let soon = Occasions.upcoming(store.occasions, today: store.today)
        if !soon.isEmpty && occasionsOn {
            Section { OccasionsSoonCard(soon: soon).cardRow(.single) }
        }
        let dueGoals = goalsOn ? Goals.due(store.visibleGoals, today: store.today) : []
        if !dueGoals.isEmpty {
            Section { GoalsDueCard(goals: dueGoals).cardRow(.single) }
        }
        let steps = goalsOn && goalStepsOn ? Goals.stepsForToday(store.visibleGoals, today: store.today) : []
        if !steps.isEmpty {
            Section { GoalStepsCard(steps: steps) { openGoal = $0 }.cardRow(.single) }
        }
        if goalsOn && lookbackOn, let lookback = store.waitingLookback {
            Section { LookbackCard(lookback: lookback) { lookingBack = lookback.span }.cardRow(.single) }
        }
        if weeklyOn && store.showsWeeklyReport {
            Section { WeeklyReportCard(report: store.weeklyReport) { store.closeWeeklyReport() }.cardRow(.single) }
        }
        if challengesOn, let challenge = store.seasonalChallenge {
            Section { SeasonalChallengeCard(challenge: challenge).cardRow(.single) }
        }
        if tipsOn, let tip = store.frequencySuggestions.first {
            Section { FrequencyTipCard(suggestion: tip).cardRow(.single) }
        }
        Section { CalendarPicker(selected: $selected).cardRow(.single) }
    }

    /// Her rule: Návyky, Domov and Připomínky, always in this order; sorting and the person filter on top.
    @ViewBuilder private func daySections(entries: [DayEntry], visible: [DayEntry]) -> some View {
        Section {
            if selected != store.today {
                Text(CzechFormat.weekdayAndDate(selected))
                    .font(.serif(28))
                    .foregroundStyle(Theme.text)
                    .listRowInsets(EdgeInsets(top: 6, leading: 4, bottom: 0, trailing: 4))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            controls
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        }
        if visible.isEmpty {
            Section { EmptyHint(text: emptyText(entries), symbol: "sun.max").cardRow(.single) }
        }
        ForEach(TodaySection.allCases) { group in
            let items = sorted(visible.filter { section(of: $0) == group })
            if !items.isEmpty {
                Section {
                    CardTitle(emoji: group.emoji, title: group.title).cardRow(.title)
                    ForEach(items) { row($0).frame(minHeight: Theme.rowHeight).cardRow(.row) }
                    CardBottom()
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
                .font(.footnote.weight(.medium))
                .padding(.horizontal, 14).frame(minHeight: 36)
                .glass(Theme.card, in: Capsule(), lift: false)
                .foregroundStyle(Theme.text)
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
                .font(.footnote.weight(.medium))
                .lineLimit(1)
                .padding(.horizontal, 14).frame(minHeight: 36)
                .glass(on ? Theme.selected : Theme.card, in: Capsule(), solid: on ? 1 : 0.82, lift: false)
                .foregroundStyle(on ? Theme.onSelected : Theme.text)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// "Podle osob": mine first, then the others in the household's order, chores for anyone last.
    private func ownerRank(_ entry: DayEntry) -> Int {
        guard let task = taskWithTurn(of: entry) else { return 0 }
        if task.assigneeIDs.isEmpty { return task.kind == .home ? 1000 : 0 }
        if !store.myMemberIDs.isDisjoint(with: task.assigneeIDs) { return 0 }
        let order = store.activeMembers.map(\.id)
        return 1 + (task.assigneeIDs.compactMap { order.firstIndex(of: $0) }.min() ?? 900)
    }

    /// For looking only (never saved): when people take turns, its only assignee is whoever is up that day.
    private func taskWithTurn(of entry: DayEntry) -> TaskItem? {
        guard var task = self.task(of: entry) else { return nil }
        guard task.isRotating else { return task }
        switch entry {
        case .habit: break
        case .task(let occ): task.assigneeIDs = store.assigneeIDs(for: occ)
        case .projected(_, let day): task.assigneeIDs = store.planner.assigneeIDs(of: task.id, projectedOn: day)
        }
        return task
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
                            .nemoListStyle(background: false, rowHeight: 8)
                            .listSectionSpacing(Self.sectionGap)
                            .containerRelativeFrame(.horizontal) { width, _ in width * 0.42 }
                        List { daySections(entries: entries, visible: visible) }
                            .contentMargins(.bottom, 90, for: .scrollContent)
                            .nemoListStyle(background: false, rowHeight: 8)
                            .listSectionSpacing(Self.sectionGap)
                    }
                    .background(SeaBackground())
                } else {
                    List {
                        topSections
                        daySections(entries: entries, visible: visible)
                    }
                    .contentMargins(.top, 0, for: .scrollContent)
                    .contentMargins(.bottom, 90, for: .scrollContent)
                    .nemoListStyle(background: false, rowHeight: 8)
                    .listSectionSpacing(Self.sectionGap)
                    .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, offset in
                        hero.offset = offset
                        let visible = offset < hero.height - 120
                        if visible != heroVisible { heroVisible = visible }
                    }
                    .background {
                        if sceneIsCard {
                            SeaBackground()
                        } else {
                            HeroBackdrop(hero: hero, nemo: nemo, name: store.me.addressed, today: store.today)
                        }
                    }
                }
            }
            .tracksWideLayout($isWide)
            .clockOverScene(overScene)
            .navigationTitle("Dnes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(overScene ? .hidden : .automatic, for: .navigationBar)
            .toolbarColorScheme(overScene ? (Look.shared.sceneNeedsDarkText ? .light : .dark) : scheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Dnes")
                        .font(.serif(22))
                        .opacity(overScene ? 0 : 1)
                        .accessibilityHidden(overScene)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    AddItemButton(date: selected > store.today ? selected : nil)
                    Button { showSearch = true } label: { Image(systemName: "magnifyingglass") }
                        .tint(overScene ? Look.shared.sceneText : Theme.accent)
                        .accessibilityLabel("Hledat")
                    Button { showSettings = true } label: {
                        MemberAvatar(member: store.me, size: 30)
                    }
                    .accessibilityLabel("Nastavení")
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showSearch) { SearchView() }
            .sheet(item: $openGoal) { goal in
                NavigationStack { GoalDetailView(goalID: goal.id).closable() }
            }
            .sheet(item: $lookingBack) { span in
                NavigationStack { GoalLookbackView(span: span).closable() }
            }
            .onChange(of: store.today) { old, new in
                if selected == old { selected = new }
            }
        }
    }

    // MARK: - Header

    /// On its side and on iPad the scene is a card under the greeting; on an upright iPhone it
    /// reaches the edges of the screen behind the list (`HeroBackdrop`).
    private var sceneIsCard: Bool { isWide || UIDevice.current.userInterfaceIdiom == .pad }

    /// The navigation bar lies on the scene (upright iPhone, near the top).
    private var overScene: Bool { heroVisible && !sceneIsCard }

    /// Only the greeting lies right on the scene, and only in its empty sky. The date and the line
    /// of the day under it have a glass plate of their own, so they can be read in every place and
    /// at every time of day.
    @ViewBuilder private var header: some View {
        let name = store.me.addressed
        if sceneIsCard {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(HeroGreeting.hello) \(name)")
                    .font(.serif(36, relativeTo: .largeTitle))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                DayLine(today: store.today)
                    .padding(.bottom, 12)
                SceneView(environment: Look.shared.environment, time: Look.shared.time, pokes: nemo.pokes, isSick: nemo.isSick,
                          framing: .card)
                    .frame(height: UIDevice.current.userInterfaceIdiom == .pad ? 340 : 190)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                    .contentShape(Rectangle())
                    .onTapGesture { nemo.tap() }
                countsCard {
                    counts
                }
                .padding(.top, -24)
            }
            .nemoFeedback(nemo)
        } else {
            VStack(spacing: 0) {
                // The scene and the greeting show through from behind the list.
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 282)
                    .contentShape(Rectangle())
                    .onTapGesture { nemo.tap() }
                    .accessibilityElement()
                    .accessibilityLabel("\(HeroGreeting.hello) \(name). \(CzechFormat.weekdayAndDate(store.today)). \(DayLine.line(for: store.today))")
                    .accessibilityAddTraits(.isHeader)
                countsCard {
                    counts
                }
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top in hero.settle(countsTop: top) }
            }
            .nemoFeedback(nemo)
        }
    }

    private func countsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            // Lies partly over the scene, so it lets less through.
            .glass(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous), solid: 0.92)
    }

    @ViewBuilder private var counts: some View {
        let left = todayCounts
        if left.habits + left.home + left.personal == 0 {
            Text("Dnes už tě nic nečeká. Užij si den! 🎉")
                .font(.subheadline)
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity)
        } else {
            HStack(spacing: 0) {
                count(left.habits, Czech.plural(left.habits, "návyk", "návyky", "návyků"), .habits)
                count(left.home, Czech.plural(left.home, "úkol doma", "úkoly doma", "úkolů doma"), .home)
                count(left.personal, Czech.plural(left.personal, "připomínka", "připomínky", "připomínek"), .personal)
            }
        }
    }

    private func count(_ number: Int, _ word: String, _ section: TodaySection) -> some View {
        VStack(spacing: 1) {
            HStack(spacing: 7) {
                Text(section.emoji).font(.callout)
                Text("\(number)").font(.serif(31)).foregroundStyle(Theme.text)
            }
            Text(word).font(.caption).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(number) \(word)")
    }

    /// What is still open today (overdue and undated reminders included).
    private var todayCounts: (habits: Int, home: Int, personal: Int) {
        let open = allEntries(for: store.today).filter { !isClosed($0) && isMine($0) }
        return (open.filter { section(of: $0) == .habits }.count,
                open.filter { section(of: $0) == .home }.count,
                open.filter { section(of: $0) == .personal }.count)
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
        case .projected(let task, let day):
            NavigationLink { TaskDetailView(taskID: task.id) } label: {
                HStack(spacing: 10) {
                    Image(systemName: "circle.dashed").font(.title2).foregroundStyle(Theme.color(for: task.kind))
                    TaskIcon(task: task)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(task.title)
                        Chip(text: "Naplánováno podle opakování", symbol: "repeat")
                    }
                    if task.isRotating {
                        Spacer(minLength: 0)
                        AssigneeAvatars(memberIDs: store.planner.assigneeIDs(of: task.id, projectedOn: day))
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
            guard let task = taskWithTurn(of: entry) else { return true }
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
        guard let task = taskWithTurn(of: entry), !task.assigneeIDs.isEmpty else { return true }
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
            if !occ.isUndated, let t = occ.overrideTime ?? store.task(for: occ)?.dueTime { return t.hour * 60 + t.minute }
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

/// Finds things across the whole app: tasks, habits, shopping, goals, cards, occasions and check-ups.
struct SearchView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var habit: Habit?
    @State private var occasion: Occasion?
    @State private var checkup: Checkup?
    @State private var card: LoyaltyCard?

    var body: some View {
        NavigationStack {
            let found = store.search(query)
            NemoList {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    Text("Hledá se v úkolech, návycích, nákupu, cílech, kartách, narozeninách i prohlídkách.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                } else if found.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
                if !found.tasks.isEmpty {
                    NemoSection("Úkoly a připomínky") { ForEach(found.tasks) { task in taskRow(task) } }
                }
                if !found.habits.isEmpty {
                    NemoSection("Návyky") {
                        ForEach(found.habits) { item in
                            Button { habit = item } label: { HabitListRow(habit: item) }
                        }
                    }
                }
                if !found.shopping.isEmpty {
                    NemoSection("Nákup") { ForEach(found.shopping, id: \.self) { entry in shoppingRow(entry) } }
                }
                if !found.goals.isEmpty {
                    NemoSection("Cíle") {
                        ForEach(found.goals) { goal in
                            NavigationLink { GoalDetailView(goalID: goal.id) } label: {
                                HStack(spacing: 12) {
                                    GoalIconBadge(symbol: goal.symbol, colorHex: goal.colorHex, size: 32)
                                    Text(goal.title)
                                }
                            }
                        }
                    }
                }
                if !found.cards.isEmpty {
                    NemoSection("Věrnostní karty") {
                        ForEach(found.cards) { item in
                            Button { card = item } label: {
                                HStack(spacing: 12) {
                                    CardBadge(card: item, height: 36).frame(width: 56)
                                    Text(item.name)
                                }
                                .contentShape(Rectangle())
                            }
                        }
                    }
                }
                if !found.occasions.isEmpty {
                    NemoSection("Narozeniny a výročí") {
                        ForEach(found.occasions) { item in
                            Button { occasion = item } label: { OccasionRow(occasion: item) }
                        }
                    }
                }
                if !found.checkups.isEmpty {
                    NemoSection("Preventivní prohlídky") {
                        ForEach(found.checkups) { item in
                            Button { checkup = item } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    if let person = store.checkupPerson(item.personID) {
                                        Text("\(person.emoji) \(person.name)").font(.caption).foregroundStyle(Theme.muted)
                                    }
                                    CheckupRow(checkup: item)
                                }
                            }
                        }
                    }
                }
            }
            .buttonStyle(.plain)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Např. pračka, mléko, zubař")
            .navigationTitle("Hledat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { dismiss() } }
            }
            .sheet(item: $habit) { HabitFormView(existing: $0) }
            .sheet(item: $occasion) { OccasionForm(occasion: $0) }
            .sheet(item: $checkup) { CheckupForm(checkup: $0) }
            .fullScreenCover(item: $card) { LoyaltyCardDetail(card: $0) }
        }
    }

    private func taskRow(_ task: TaskItem) -> some View {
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
                        Chip(text: CzechFormat.relative(max(next.effectiveDate, store.today), today: store.today), symbol: "calendar")
                    }
                }
            }
        }
    }

    /// Tap = on the list; what is already there only says so.
    private func shoppingRow(_ entry: GroceryCatalog.Entry) -> some View {
        let onList = store.shopping.contains { $0.isOnList && $0.key == ShoppingItem.key(entry.name) }
        return Button {
            if !onList { withAnimation { store.addToShopping(entry) } }
        } label: {
            HStack(spacing: 12) {
                Text(entry.emoji).font(.title3)
                Text(entry.name)
                Spacer()
                Text(onList ? "Na seznamu" : "Přidat").font(.subheadline).foregroundStyle(onList ? Theme.muted : Theme.accent)
                Image(systemName: onList ? "checkmark.circle.fill" : "plus.circle.fill")
                    .foregroundStyle(onList ? Theme.done : Theme.accent)
            }
            .contentShape(Rectangle())
        }
    }
}

// MARK: - The scene behind the top of the list

/// Where the list is scrolled and how tall the scene is, kept apart from TodayView so scrolling
/// redraws only the scene's position.
@MainActor
@Observable
final class HeroState {
    var offset: CGFloat = 0
    /// From the top of the screen to a little below the top of the counts.
    private(set) var height: CGFloat = 450

    /// The counts lie over the scene's bottom edge; measured while the list rests at the top.
    func settle(countsTop: CGFloat) {
        guard abs(offset) < 1, countsTop > 100 else { return }
        let new = countsTop + 56
        if abs(new - height) > 0.5 { height = new }
    }
}

private struct HeroBackdrop: View {
    let hero: HeroState
    let nemo: NemoTaps
    let name: String
    let today: LocalDate

    var body: some View {
        let look = Look.shared
        // Scrolls away with the list; pulling the list down stretches the sky.
        let stretch = max(0, -hero.offset)
        let shade: Color = look.sceneNeedsDarkText ? .white : Color(hex: "#141A3C")
        ZStack(alignment: .top) {
            SeaBackground()
            GeometryReader { area in
                let top = area.frame(in: .global).minY
                SceneView(environment: look.environment, time: look.time, pokes: nemo.pokes, isSick: nemo.isSick)
                    .frame(width: area.size.width, height: hero.height + stretch)
                    .overlay {
                        if nemo.isSick {
                            GeometryReader { box in
                                SickSplash(size: 90).position(x: box.size.width * 0.42, y: box.size.height * 0.78)
                            }
                        }
                    }
                    .overlay(alignment: .top) {
                        // Bright skies with white text are a little darker behind the greeting.
                        if !look.sceneNeedsDarkText {
                            VStack(spacing: 0) {
                                shade.opacity(0.32).frame(height: top + 50 + stretch)
                                LinearGradient(colors: [shade.opacity(0.32), shade.opacity(0)], startPoint: .top, endPoint: .bottom)
                                    .frame(height: 80)
                            }
                        }
                    }
                    .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 40, bottomTrailingRadius: 40, style: .continuous))
                    // From the very top of the screen, under the navigation bar.
                    .offset(y: -top - max(0, hero.offset))
                // In the sky, beside the buttons of the navigation bar.
                VStack(alignment: .leading, spacing: 2) {
                    HeroGreeting(name: name)
                        .foregroundStyle(look.sceneText)
                        .shadow(color: shade.opacity(0.4), radius: 5, y: 1)
                        .frame(maxWidth: max(120, area.size.width - 150), alignment: .leading)
                    DayLine(today: today)
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .glass(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous), solid: 0.88)
                        .frame(maxWidth: max(120, area.size.width - 40), alignment: .leading)
                }
                .padding(.leading, 20)
                .offset(y: -50 - hero.offset)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// "Sobota 2. ledna" and the line of the day.
private struct DayLine: View {
    let today: LocalDate

    static func line(for today: LocalDate) -> String {
        Whimsy.lineOfTheDay(today.year * 400 + today.month * 31 + today.day)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(CzechFormat.weekdayAndDate(today))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.text)
            Text(Self.line(for: today))
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
    }
}

/// "Dobré ráno, / Barbora" in two tight lines.
private struct HeroGreeting: View {
    let name: String

    static var hello: String {
        // By the clock, not by the light: in January it is dark at seven in the morning too.
        switch Calendar.current.component(.hour, from: Date()) {
        case 4..<10: return "Dobré ráno,"
        case 10..<18: return "Ahoj,"
        default: return "Dobrý večer,"
        }
    }

    var body: some View {
        // The font's own line spacing is too loose for a heading.
        VStack(alignment: .leading, spacing: -15) {
            Text(Self.hello)
            Text(name)
        }
        .font(.serif(46, relativeTo: .largeTitle))
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

private extension View {
    func nemoFeedback(_ nemo: NemoTaps) -> some View {
        sensoryFeedback(.impact(flexibility: .soft), trigger: nemo.pokes)
            .sensoryFeedback(.error, trigger: nemo.isSick) { _, sick in sick }
    }
}
