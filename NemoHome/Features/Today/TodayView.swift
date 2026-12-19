import SwiftUI
import NemoCore

/// Sections of the Today screen. Their order is set in Settings → Pořadí na kartě Dnes.
enum TodaySection: String, CaseIterable, Identifiable {
    case overdue, habits, personal, home, upcoming
    var id: String { rawValue }

    var title: String {
        switch self {
        case .overdue: return "Po termínu"
        case .habits: return "Osobní návyky"
        case .personal: return "Osobní úkoly"
        case .home: return "Domácnost"
        case .upcoming: return "Nadcházející"
        }
    }

    var symbol: String {
        switch self {
        case .overdue: return "exclamationmark.triangle.fill"
        case .habits: return "flame.fill"
        case .personal: return "checklist"
        case .home: return "house.fill"
        case .upcoming: return "calendar"
        }
    }

    var color: Color {
        switch self {
        case .overdue: return Theme.overdue
        case .habits: return Theme.habit
        case .personal: return Theme.personal
        case .home: return Theme.home
        case .upcoming: return .secondary
        }
    }

    static let defaultOrder = "overdue,habits,personal,home,upcoming"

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

struct TodayView: View {
    @Environment(AppStore.self) private var store
    @AppStorage("todayOrder") private var orderString = TodaySection.defaultOrder
    @State private var showSettings = false
    @State private var showSearch = false
    @State private var showUpcoming = false
    @State private var showDone = true

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        let summary = store.summary
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header(summary)
                    ForEach(TodaySection.order(from: orderString)) { section in
                        sectionView(section, summary: summary)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 100)
            }
            .background(Theme.background)
            .navigationTitle("Dnes")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSearch = true } label: { Image(systemName: "magnifyingglass") }
                        .accessibilityLabel("Hledat")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { withAnimation { showDone.toggle() } } label: {
                        Image(systemName: showDone ? "eye" : "eye.slash")
                    }
                    .accessibilityLabel(showDone ? "Skrýt splněné" : "Zobrazit splněné")
                    Button { showSettings = true } label: {
                        MemberAvatar(member: store.me, size: 30)
                    }
                    .accessibilityLabel("Nastavení")
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showSearch) { SearchView() }
        }
    }

    @ViewBuilder
    private func sectionView(_ section: TodaySection, summary: DailySummary) -> some View {
        switch section {
        case .overdue:
            let overdue = store.overdue
            if !overdue.isEmpty {
                block(section, trailing: "\(overdue.count)") {
                    grid { ForEach(overdue) { TaskTile(occurrence: $0) } }
                }
            }
        case .habits:
            let habits = store.habits(on: store.today)
            let visible = showDone ? habits : habits.filter { store.habitStatus($0, on: store.today) != .done }
            block(section, trailing: "\(summary.habitsDone)/\(summary.habitsTotal)") {
                if visible.isEmpty {
                    EmptyHint(text: habits.isEmpty ? "Dnes žádné návyky" : "Všechny návyky splněny", symbol: "leaf")
                } else {
                    grid { ForEach(visible) { HabitTile(habit: $0) } }
                }
            }
        case .personal:
            let dated = store.todayOccurrences(.reminder)
            let items = (showDone ? dated : dated.filter(\.isOpen)) + store.undated
            block(section, trailing: "\(summary.remindersDone)/\(summary.remindersTotal)") {
                if items.isEmpty {
                    EmptyHint(text: "Žádné osobní úkoly na dnešek")
                } else {
                    grid { ForEach(items) { TaskTile(occurrence: $0) } }
                }
            }
        case .home:
            let home = store.todayOccurrences(.home)
            let items = showDone ? home : home.filter(\.isOpen)
            block(section, trailing: "\(home.filter { $0.status == .done }.count)/\(home.count)") {
                if items.isEmpty {
                    EmptyHint(text: "Doma je dnes hotovo", symbol: "house")
                } else {
                    grid { ForEach(items) { TaskTile(occurrence: $0) } }
                }
            }
        case .upcoming:
            let upcoming = store.upcoming()
            VStack(alignment: .leading, spacing: 10) {
                Button { withAnimation(.snappy) { showUpcoming.toggle() } } label: {
                    HStack {
                        SectionHeader(title: section.title, symbol: section.symbol, color: section.color,
                                      trailing: "\(upcoming.count)")
                        Image(systemName: "chevron.right")
                            .rotationEffect(.degrees(showUpcoming ? 90 : 0))
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
                if showUpcoming {
                    if upcoming.isEmpty {
                        EmptyHint(text: "Příštích 7 dní je volno", symbol: "sun.max")
                    } else {
                        grid { ForEach(upcoming) { TaskTile(occurrence: $0, showDate: true) } }
                    }
                }
            }
        }
    }

    private func block<Content: View>(_ section: TodaySection, trailing: String,
                                      @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: section.title, symbol: section.symbol, color: section.color, trailing: trailing)
            content()
        }
    }

    private func grid<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        LazyVGrid(columns: columns, spacing: 10, content: content)
    }

    private func header(_ summary: DailySummary) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(CzechFormat.weekdayAndDate(store.today))
                    .font(.title3.weight(.semibold))
                Text(greeting(summary))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Chip(text: "Hotovo \(summary.done)", symbol: "checkmark", color: Theme.done)
                    Chip(text: "Zbývá \(summary.remaining)", symbol: "circle.dashed", color: Theme.personal)
                    if summary.overdue > 0 {
                        Chip(text: "Po termínu \(summary.overdue)", color: Theme.overdue)
                    }
                }
            }
            Spacer(minLength: 0)
            ZStack {
                ProgressRing(progress: summary.progress, lineWidth: 9)
                Text("\(Int((summary.progress * 100).rounded())) %")
                    .font(.headline.monospacedDigit())
                    .contentTransition(.numericText())
            }
            .frame(width: 76, height: 76)
        }
        .padding(Theme.padding)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }

    private func greeting(_ summary: DailySummary) -> String {
        if summary.total == 0 { return "Dnes nic naplánovaného. Užij si den." }
        if summary.remaining == 0 { return "Všechno hotovo. Skvělá práce! 🎉" }
        return "Čeká tě ještě " + Czech.count(summary.remaining, "úkol", "úkoly", "úkolů") + "."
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
