import SwiftUI
import Charts
import CoreTransferable
import UniformTypeIdentifiers
import NemoCore

struct StatisticsView: View {
    enum Area: String, CaseIterable, Identifiable {
        case personal = "Návyky"
        case tasks = "Úkoly"
        case home = "Domácnost"
        var id: String { rawValue }
    }

    @Environment(AppStore.self) private var store
    @State private var area: Area = .personal
    @State private var period = 30

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Oblast", selection: $area) {
                        ForEach(Area.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Picker("Období", selection: $period) {
                        Text("7 dní").tag(7)
                        Text("30 dní").tag(30)
                        Text("90 dní").tag(90)
                        Text("Rok").tag(365)
                    }
                    .pickerStyle(.segmented)

                    switch area {
                    case .personal: HabitStatsSection(period: period)
                    case .tasks: TaskStatsSection(period: period, kind: .reminder)
                    case .home: HomeStatsSection(period: period)
                    }
                }
                .padding()
            }
            .background(Theme.background)
            .navigationTitle("Statistiky")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: CSVFile(text: CSVExport.history(planner: store.planner, rooms: store.rooms,
                                                                    members: store.members)),
                              preview: SharePreview("NEMO home – historie.csv", image: Image(systemName: "tablecells"))) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Exportovat statistiky")
                }
            }
        }
    }
}

/// Shares the history as a real .csv file (opens in Numbers / Excel).
struct CSVFile: Transferable {
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("NEMO-home-historie.csv")
            try Data(file.text.utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

struct StatTile: View {
    let title: String
    let value: String
    var symbol: String
    var color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: symbol).font(.caption).foregroundStyle(color)
            Text(value).font(.title2.bold().monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Habits

struct HabitStatsSection: View {
    @Environment(AppStore.self) private var store
    let period: Int

    struct Ranked: Identifiable {
        let habit: Habit
        let rate: Double?
        var id: UUID { habit.id }
    }

    struct Point: Identifiable {
        let id: LocalDate
        let date: Date
        let rate: Double
    }

    var body: some View {
        let today = store.today
        let start = today.adding(days: -(period - 1))
        let habits = store.activeHabits
        let completions = store.planner.habitCompletions.filter { $0.date >= start && $0.date <= today }
        let done = completions.filter { $0.status == .done }.count
        let skipped = completions.filter { $0.status == .skipped }.count
        let bestStreak = habits.map { store.habitSummary($0).currentStreak }.max() ?? 0
        let points = buckets(start: start, today: today)
        let ranked = habits.map { h in Ranked(habit: h, rate: rate(h, from: start, to: today)) }
            .filter { $0.rate != nil }
            .sorted { ($0.rate ?? 0) > ($1.rate ?? 0) }
        let overall = HabitStatsSection.average(ranked.compactMap(\.rate))

        VStack(spacing: 16) {
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    StatTile(title: "Splnění", value: "\(done)", symbol: "checkmark.circle", color: Theme.done)
                    StatTile(title: "Úspěšnost", value: CzechFormat.percent(overall), symbol: "percent", color: Theme.habit)
                }
                GridRow {
                    StatTile(title: "Nejlepší streak", value: "\(bestStreak)",
                             symbol: "flame.fill", color: Theme.brand)
                    StatTile(title: "Přeskočeno", value: "\(skipped)", symbol: "forward.end", color: Theme.skipped)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Vývoj úspěšnosti")
                    Chart(points) { p in
                        AreaMark(x: .value("Den", p.date), y: .value("Úspěšnost", p.rate))
                            .foregroundStyle(Theme.habit.opacity(0.15))
                            .interpolationMethod(.monotone)
                        LineMark(x: .value("Den", p.date), y: .value("Úspěšnost", p.rate))
                            .foregroundStyle(Theme.habit)
                            .interpolationMethod(.monotone)
                    }
                    .chartYScale(domain: 0...1)
                    .chartYAxis {
                        AxisMarks(values: [0, 0.5, 1]) { v in
                            AxisGridLine()
                            AxisValueLabel { Text("\(Int((v.as(Double.self) ?? 0) * 100)) %") }
                        }
                    }
                    .frame(height: 180)
                    Text("Přeskočené a pozastavené dny se do úspěšnosti nepočítají.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Kalendář aktivity")
                    ActivityHeatmap(start: start, today: today)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Série jednotlivých návyků", symbol: "flame.fill", color: Theme.brand)
                    if habits.isEmpty { EmptyHint(text: "Zatím žádné návyky") }
                    ForEach(habits) { habit in
                        NavigationLink { HabitStatsDetailView(habitID: habit.id) } label: {
                            let summary = store.habitSummary(habit)
                            HStack {
                                HabitIcon(icon: habit.emoji, color: Color(hex: habit.colorHex), font: .body)
                                Text(habit.name).foregroundStyle(.primary)
                                Spacer()
                                Label(HabitStatsSection.streakText(summary.currentStreak, summary.streakUnit),
                                      systemImage: "flame.fill")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(summary.currentStreak > 0 ? Theme.brand : .secondary)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                            }
                            .font(.subheadline)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Nejpravidelnější návyky", symbol: "trophy", color: Theme.postponed)
                    ForEach(ranked.prefix(3)) { item in habitLine(item.habit, item.rate) }
                    if ranked.count > 3 {
                        Divider().padding(.vertical, 4)
                        SectionHeader(title: "Nejnižší úspěšnost", symbol: "arrow.down.right", color: Theme.overdue)
                        ForEach(Array(ranked.suffix(min(3, ranked.count - 3)).reversed())) { item in habitLine(item.habit, item.rate) }
                    }
                }
            }
        }
    }

    private func habitLine(_ habit: Habit, _ rate: Double?) -> some View {
        HStack {
            HabitIcon(icon: habit.emoji, color: Color(hex: habit.colorHex), font: .body)
            Text(habit.name)
            Spacer()
            ProgressView(value: rate ?? 0).frame(width: 80).tint(Color(hex: habit.colorHex))
            Text(CzechFormat.percent(rate)).font(.subheadline.monospacedDigit()).frame(width: 48, alignment: .trailing)
        }
        .font(.subheadline)
    }

    private func rate(_ habit: Habit, from: LocalDate, to: LocalDate) -> Double? {
        var done = 0, judged = 0
        for day in from.through(to) {
            switch store.habitStatus(habit, on: day) {
            case .done: done += 1; judged += 1
            case .missed: judged += 1
            default: break
            }
        }
        return judged > 0 ? Double(done) / Double(judged) : nil
    }

    /// Daily points for short periods, weekly averages for 90 days and a year.
    private func buckets(start: LocalDate, today: LocalDate) -> [Point] {
        let habits = store.activeHabits
        let completions = store.planner.habitCompletions
        let step = period > 31 ? 7 : 1
        var points: [Point] = []
        var cursor = start
        while cursor <= today {
            let end = min(today, cursor.adding(days: step - 1))
            let rates = cursor.through(end).compactMap {
                HabitStats.dailyRate(habits: habits, completions: completions, on: $0, today: today)
            }
            if let avg = HabitStatsSection.average(rates) {
                points.append(Point(id: cursor, date: cursor.startOfDay(), rate: avg))
            }
            cursor = cursor.adding(days: step)
        }
        return points
    }

    static func streakText(_ n: Int, _ unit: HabitSummary.StreakUnit) -> String {
        switch unit {
        case .days: return Czech.count(n, "den", "dny", "dní")
        case .weeks: return Czech.count(n, "týden", "týdny", "týdnů")
        case .months: return Czech.count(n, "měsíc", "měsíce", "měsíců")
        }
    }

    static func average(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
}

/// One square per day, coloured by the share of habits done that day.
struct ActivityHeatmap: View {
    @Environment(AppStore.self) private var store
    let start: LocalDate
    let today: LocalDate

    var body: some View {
        let first = start.startOfWeek
        let days = first.through(today)
        let columns = max(1, (days.count + 6) / 7)
        let cell: CGFloat = columns > 26 ? 5 : columns > 8 ? 10 : 16
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHGrid(rows: Array(repeating: GridItem(.fixed(cell), spacing: 3), count: 7), spacing: 3) {
                ForEach(days, id: \.self) { day in
                    let rate = day < start ? nil : HabitStats.dailyRate(habits: store.activeHabits,
                                                                       completions: store.planner.habitCompletions,
                                                                       on: day, today: today)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(rate.map { Theme.habit.opacity(0.15 + 0.85 * $0) } ?? Theme.subtle)
                        .frame(width: cell, height: cell)
                }
            }
        }
        .defaultScrollAnchor(.trailing)
        .accessibilityLabel("Kalendář aktivity návyků")
    }
}

// MARK: - Tasks

struct TaskStatsSection: View {
    @Environment(AppStore.self) private var store
    let period: Int
    let kind: TaskItem.Kind?

    struct Bar: Identifiable {
        var id: String { "\(week)-\(status)" }
        let week: Date
        let status: String
        let count: Int
    }

    var body: some View {
        let today = store.today
        let start = today.adding(days: -(period - 1))
        let s = TaskStats.summary(planner: store.planner, kind: kind, from: start, through: today)
        let bars = weeklyBars(start: start, today: today)

        VStack(spacing: 16) {
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    StatTile(title: "Vytvořeno", value: "\(s.created)", symbol: "plus.circle", color: Theme.personal)
                    StatTile(title: "Splněno", value: "\(s.done)", symbol: "checkmark.circle", color: Theme.done)
                }
                GridRow {
                    StatTile(title: "Nesplněno (po termínu)", value: "\(s.overdue)", symbol: "exclamationmark.circle", color: Theme.overdue)
                    StatTile(title: "Přeskočeno", value: "\(s.skipped)", symbol: "forward.end", color: Theme.skipped)
                }
                GridRow {
                    StatTile(title: "Odloženo", value: "\(s.postponed)", symbol: "arrow.turn.up.right", color: Theme.postponed)
                    StatTile(title: "Úspěšnost", value: CzechFormat.percent(s.successRate), symbol: "percent", color: Theme.brand)
                }
            }
            if let delay = s.averageDelayDays {
                Card {
                    HStack {
                        Label("Průměrná doba dokončení", systemImage: "timer")
                        Spacer()
                        Text(delay < 0.05 ? "v den termínu" : String(format: "%.1f dne po termínu", delay))
                            .foregroundStyle(.secondary)
                    }
                    .font(.subheadline)
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Po týdnech")
                    Chart(bars) { b in
                        BarMark(x: .value("Týden", b.week, unit: .weekOfYear), y: .value("Počet", b.count))
                            .foregroundStyle(by: .value("Stav", b.status))
                    }
                    .chartForegroundStyleScale([
                        "Splněno": Theme.done, "Přeskočeno": Theme.skipped, "Po termínu": Theme.overdue,
                    ])
                    .frame(height: 200)
                }
            }
        }
    }

    private func weeklyBars(start: LocalDate, today: LocalDate) -> [Bar] {
        var bars: [Bar] = []
        var week = start.startOfWeek
        let ids = Set(store.planner.activeTasks.filter { kind == nil || $0.kind == kind }.map(\.id))
        while week <= today {
            let end = week.adding(days: 6)
            let occs = store.planner.occurrences.filter {
                ids.contains($0.taskID) && $0.effectiveDate >= max(week, start) && $0.effectiveDate <= min(end, today)
            }
            let date = week.startOfDay()
            bars.append(Bar(week: date, status: "Splněno", count: occs.filter { $0.status == .done }.count))
            bars.append(Bar(week: date, status: "Přeskočeno", count: occs.filter { $0.status == .skipped }.count))
            bars.append(Bar(week: date, status: "Po termínu", count: occs.filter { $0.isOverdue(today: today) }.count))
            week = week.adding(days: 7)
        }
        return bars
    }
}

// MARK: - Household

struct HomeStatsSection: View {
    @Environment(AppStore.self) private var store
    let period: Int

    var body: some View {
        let today = store.today
        let start = today.adding(days: -(period - 1))
        let byRoom = TaskStats.doneByRoom(planner: store.planner, rooms: store.rooms, from: start, through: today)
        let byMember = TaskStats.doneByMember(planner: store.planner, members: store.members, from: start, through: today)
        let byTask = TaskStats.doneByTask(planner: store.planner, kind: .home, from: start, through: today)
        let months = TaskStats.monthlyRates(planner: store.planner, kind: .home, months: 6, today: today)
        let recent = store.planner.occurrences
            .filter { $0.status == .done && store.task(for: $0)?.kind == .home }
            .sorted { ($0.closedAt ?? .distantPast) > ($1.closedAt ?? .distantPast) }
            .prefix(8)

        VStack(spacing: 16) {
            TaskStatsSection(period: period, kind: .home)

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Splněno podle místností", symbol: "square.grid.2x2", color: Theme.home)
                    Chart(byRoom) { item in
                        BarMark(x: .value("Počet", item.count), y: .value("Místnost", item.key))
                            .foregroundStyle(Theme.home.gradient)
                            .annotation(position: .trailing) { Text("\(item.count)").font(.caption2).foregroundStyle(.secondary) }
                    }
                    .frame(height: CGFloat(max(1, byRoom.count)) * 28 + 20)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Podle členů domácnosti", symbol: "person.2", color: Theme.personal)
                    Chart(byMember) { item in
                        SectorMark(angle: .value("Počet", item.count), innerRadius: .ratio(0.6), angularInset: 2)
                            .foregroundStyle(by: .value("Člen", item.key))
                    }
                    .frame(height: 180)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Úspěšnost po měsících", symbol: "calendar", color: Theme.brand)
                    Chart(months) { m in
                        BarMark(x: .value("Měsíc", LocalDate(m.year, m.month, 1).startOfDay(), unit: .month),
                                y: .value("Úspěšnost", m.rate ?? 0))
                            .foregroundStyle(Theme.brand.gradient)
                    }
                    .chartYScale(domain: 0...1)
                    .chartYAxis {
                        AxisMarks(values: [0, 0.5, 1]) { v in
                            AxisGridLine()
                            AxisValueLabel { Text("\(Int((v.as(Double.self) ?? 0) * 100)) %") }
                        }
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .month)) { _ in
                            AxisValueLabel(format: .dateTime.month(.abbreviated).locale(CzechFormat.locale))
                        }
                    }
                    .frame(height: 160)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Nejčastější domácí práce", symbol: "list.number")
                    ForEach(byTask.prefix(6)) { item in
                        HStack {
                            Text(item.key)
                            Spacer()
                            Text("\(item.count)×").monospacedDigit().foregroundStyle(.secondary)
                        }
                        .font(.subheadline)
                    }
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Historie údržby", symbol: "clock.arrow.circlepath")
                    ForEach(Array(recent)) { occ in
                        HStack {
                            Text(store.title(of: occ))
                            Spacer()
                            if let who = store.member(occ.closedBy) { MemberAvatar(member: who, size: 20) }
                            Text(CzechFormat.shortDate(occ.closedAt.map { LocalDate(date: $0) } ?? occ.effectiveDate))
                                .foregroundStyle(.secondary)
                        }
                        .font(.subheadline)
                    }
                }
            }
        }
    }
}

/// Streaks, success rates and the last 12 weeks of one habit.
struct HabitStatsDetailView: View {
    @Environment(AppStore.self) private var store
    let habitID: UUID

    var body: some View {
        if let habit = store.planner.habits.first(where: { $0.id == habitID }) {
            let summary = store.habitSummary(habit)
            let gridStart = store.today.startOfWeek.adding(days: -7 * 11)
            let gridDays = gridStart.through(store.today.startOfWeek.adding(days: 6))
            ScrollView {
                VStack(spacing: 16) {
                    Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                        GridRow {
                            StatTile(title: "Aktuální série",
                                     value: HabitStatsSection.streakText(summary.currentStreak, summary.streakUnit),
                                     symbol: "flame.fill", color: Theme.brand)
                            StatTile(title: "Nejdelší série",
                                     value: HabitStatsSection.streakText(summary.longestStreak, summary.streakUnit),
                                     symbol: "trophy", color: Theme.postponed)
                        }
                        GridRow {
                            StatTile(title: "Úspěšnost 7 dní", value: CzechFormat.percent(summary.rate7),
                                     symbol: "percent", color: Theme.habit)
                            StatTile(title: "Úspěšnost 30 dní", value: CzechFormat.percent(summary.rate30),
                                     symbol: "percent", color: Theme.habit)
                        }
                    }
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeader(title: "Posledních 12 týdnů")
                            HabitHeatmap(habit: habit, days: gridDays) { store.habitStatus(habit, on: $0) }
                            StatusLegend()
                            Text("Celkem splněno: \(summary.totalDone)×").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding()
            }
            .background(Theme.background)
            .navigationTitle(habit.name)
            .navigationBarTitleDisplayMode(.inline)
        } else {
            ContentUnavailableView("Návyk byl smazán", systemImage: "trash")
        }
    }
}
