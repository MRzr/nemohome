import SwiftUI
import Charts
import NemoCore

// MARK: - Tab

/// "Cíle": resolutions and long-term goals. No daily ticking: a short check-in once a week or
/// month, and NEMO shows whether each goal keeps pace with the time that has passed.
struct GoalsView: View {
    @Environment(AppStore.self) private var store
    /// On iPhone with six features on, Statistics is the second page of this tab (5 tabs fit).
    var showsStatisticsButton = false
    @State private var editing: Goal? = nil
    @State private var checkingIn: Goal? = nil
    @State private var reviewing: Goal? = nil
    @State private var filter: Goal.Horizon? = nil
    @State private var showFinished = false
    @AppStorage(AppFeature.goalLookback.key) private var lookbackOn = true
    /// "Statistika | Předsevzetí" like "Členové | Místnosti" in Domov; opens on Statistika (her wish).
    @State private var page: Page = .statistics

    enum Page: String, CaseIterable, Identifiable {
        case statistics = "Statistika"
        case goals = "Předsevzetí"
        var id: String { rawValue }
    }

    var body: some View {
        let today = store.today
        let goals = store.visibleGoals
        let active = Goals.active(goals, today: today)
        let shown = active.filter { filter == nil || $0.horizon == filter }
        let horizons = Goal.Horizon.allCases.filter { h in active.contains { $0.horizon == h } }
        let finished = Goals.finished(goals)
        NavigationStack {
            Group {
            if showsStatisticsButton && page == .statistics {
                StatisticsContent(onScene: true)
            } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if goals.isEmpty {
                        GoalsEmptyState { editing = $0 }
                    } else {
                        GoalsYearHero(goals: goals, today: today)
                        if lookbackOn { LookbackEntry() }

                        let due = Goals.due(goals, today: today)
                        if !due.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionHeader(title: "Čeká na tebe", symbol: "bell.badge.fill", color: Theme.brand)
                                ForEach(due) { goal in
                                    GoalDueRow(goal: goal) {
                                        if goal.needsReview(on: today) { reviewing = goal } else { checkingIn = goal }
                                    }
                                }
                            }
                        }

                        if horizons.count > 1 {
                            Picker("Období", selection: $filter) {
                                Text("Vše").tag(Goal.Horizon?.none)
                                ForEach(horizons, id: \.self) { Text($0.czech).tag(Goal.Horizon?.some($0)) }
                            }
                            .pickerStyle(.segmented)
                        }

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                            ForEach(shown) { goal in
                                NavigationLink(value: goal.id) { GoalCard(goal: goal, today: today) }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button { checkingIn = goal } label: { Label("Check-in", systemImage: "checkmark.message") }
                                        Button { editing = goal } label: { Label("Upravit", systemImage: "pencil") }
                                        Button { reviewing = goal } label: { Label("Vyhodnotit a ukončit", systemImage: "flag.checkered") }
                                    }
                            }
                            Button { editing = Goal.new(horizon: filter ?? .year, today: today) } label: {
                                VStack(spacing: 8) {
                                    Image(systemName: "plus").font(.title2)
                                    Text("Nový cíl").font(.subheadline)
                                }
                                .frame(maxWidth: .infinity, minHeight: 120)
                                .foregroundStyle(Theme.muted)
                                .background(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                                    .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                                    .foregroundStyle(Theme.muted.opacity(0.5)))
                            }
                            .buttonStyle(.plain)
                        }

                        if !finished.isEmpty {
                            DisclosureGroup(isExpanded: $showFinished) {
                                VStack(spacing: 8) {
                                    ForEach(finished) { goal in
                                        NavigationLink(value: goal.id) { FinishedGoalRow(goal: goal) }
                                            .buttonStyle(.plain)
                                    }
                                }
                                .padding(.top, 8)
                            } label: {
                                Label("Hotové cíle (\(finished.count))", systemImage: "trophy.fill")
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                            }
                            .tint(Theme.muted)
                        }
                    }
                }
                .padding()
                .padding(.bottom, 80)
            }
            .drivesSceneHeader()
            }
            }
            .background(SeaBackground())
            .sceneHeader(showsStatisticsButton && page == .statistics ? "Statistika" : "Cíle") {
                if showsStatisticsButton {
                    Picker("Zobrazení", selection: $page) {
                        ForEach(Page.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationDestination(for: UUID.self) { GoalDetailView(goalID: $0) }
            .navigationDestination(for: LookbackSpan.self) { GoalLookbackView(span: $0) }
            .toolbar {
                if !(showsStatisticsButton && page == .statistics) {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { editing = Goal.new(horizon: filter ?? .year, today: today) } label: { Image(systemName: "plus") }
                            .accessibilityLabel("Nový cíl")
                            .tint(Look.shared.sceneText)
                    }
                }
            }
            .sheet(item: $editing) { GoalEditor(goal: $0) }
            .sheet(item: $checkingIn) { GoalCheckInSheet(goal: $0) }
            .sheet(item: $reviewing) { GoalReviewSheet(goal: $0) }
        }
    }
}

// MARK: - Pieces

/// A goal's icon the way Apple draws app and Settings icons: a white, filled SF Symbol on a
/// rounded square in the goal's colour.
struct GoalIconBadge: View {
    let symbol: String
    let colorHex: String
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: RoomIconBadge.filled(symbol))
            .font(.system(size: size * 0.48, weight: .semibold))
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Color(hex: colorHex).gradient, in: RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
            .accessibilityHidden(true)
    }
}

extension Goal {
    var color: Color { Color(hex: colorHex) }
    var gradient: LinearGradient {
        LinearGradient(colors: [color, color.opacity(0.62)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// The year at a glance: a big ring with the average progress and three small numbers.
private struct GoalsYearHero: View {
    let goals: [Goal]
    let today: LocalDate

    var body: some View {
        let summary = Goals.summary(goals, year: today.year, today: today)
        HStack(spacing: 18) {
            ZStack {
                ProgressRing(progress: summary.averageProgress, lineWidth: 12, color: Theme.peach)
                VStack(spacing: 0) {
                    Text("\(Int((summary.averageProgress * 100).rounded()))")
                        .font(.serif(32))
                    Text("%").font(.caption.weight(.semibold))
                }
                .foregroundStyle(Theme.text)
            }
            .frame(width: 92, height: 92)
            VStack(alignment: .leading, spacing: 6) {
                Text("Rok \(String(today.year))")
                    .font(.serif(28))
                Text(GoalsYearHero.line(for: today))
                    .font(.subheadline)
                HStack(spacing: 6) {
                    HeroChip(text: Czech.count(summary.total, "cíl", "cíle", "cílů"), symbol: "target")
                    HeroChip(text: "\(summary.onTrack) v pohodě", symbol: "water.waves")
                    if summary.achieved > 0 {
                        HeroChip(text: "\(summary.achieved) 🏆", symbol: nil)
                    }
                }
            }
            .foregroundStyle(Theme.text)
            Spacer(minLength: 0)
        }
        .padding(18)
        .glass(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }

    /// How much of the year is behind us.
    static func line(for today: LocalDate) -> String {
        let year = Goal.Horizon.year.period(containing: today)
        let total = year.lowerBound.days(until: year.upperBound) + 1
        let done = year.lowerBound.days(until: today) + 1
        let percent = Int((Double(done) / Double(total) * 100).rounded())
        return "Za námi je \(percent) % roku. Plave se dál! 🐠"
    }
}

private struct HeroChip: View {
    let text: String
    let symbol: String?

    var body: some View {
        HStack(spacing: 3) {
            if let symbol { Image(systemName: symbol) }
            Text(text)
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Theme.inset, in: Capsule())
    }
}

/// The goal's tile: colour gradient, icon, ring, pace and a bar of progress vs. time.
struct GoalCard: View {
    @AppStorage(AppFeature.goalSplit.key) private var splitOn = true
    let goal: Goal
    let today: LocalDate

    var body: some View {
        let pace = goal.pace(on: today)
        let ink = goal.color.onFilled
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                GoalIconBadge(symbol: goal.symbol, colorHex: goal.colorHex, size: 44)
                    .overlay(RoundedRectangle(cornerRadius: 44 * 0.26, style: .continuous).stroke(.white.opacity(0.7), lineWidth: 1.5))
                VStack(alignment: .leading, spacing: 2) {
                    Text(goal.title)
                        .font(.headline)
                        .lineLimit(2)
                    Text(goal.periodLabel + (goal.shared ? " · společný" : ""))
                        .font(.caption)
                }
                Spacer(minLength: 0)
                ZStack {
                    ProgressRing(progress: goal.progress, lineWidth: 6, color: ink)
                    Text("\(Int((goal.progress * 100).rounded()))%")
                        .font(.caption2.weight(.bold))
                }
                .frame(width: 48, height: 48)
            }
            ProgressVsTimeBar(progress: goal.progress, elapsed: goal.expected(on: today), color: ink)
            HStack {
                Text("\(pace.emoji) \(pace.czech)")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(ink.opacity(0.12), in: Capsule())
                Spacer()
                Text(goal.progressText)
                    .font(.caption)
            }
            if splitOn, !goal.isFinished, let part = goal.split(on: today)?.current {
                Label("\(part.label.capitalizedFirst): \(part.text(unit: goal.unit))", systemImage: part.isMet ? "checkmark.circle.fill" : "flag.fill")
                    .font(.caption.weight(.semibold))
            }
            Text(nextLine)
                .font(.caption2)
        }
        .foregroundStyle(ink)
        .padding(16)
        .glass(goal.color.filled, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous), solid: 1, gloss: 0.2)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var nextLine: String {
        if goal.needsReview(on: today) { return "🏁 Čas vyhodnotit" }
        if goal.isCheckInDue(on: today) { return "💬 Čeká check-in" }
        let next = goal.nextCheckIn
        return "Další check-in: " + CzechFormat.relative(next, today: today).lowercasedFirst
    }
}

extension String {
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}

/// A bar of progress with a small marker where it "should" be by now.
struct ProgressVsTimeBar: View {
    let progress: Double
    let elapsed: Double
    var color: Color = .white

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.25))
                Capsule().fill(color)
                    .frame(width: max(8, width * min(1, progress)))
                    .animation(.spring(duration: 0.5), value: progress)
                // "Today": where an evenly paced goal would be.
                RoundedRectangle(cornerRadius: 1)
                    .fill(color)
                    .frame(width: 3, height: 16)
                    .shadow(color: .black.opacity(0.25), radius: 1)
                    .offset(x: min(width - 3, max(0, width * elapsed - 1.5)))
            }
        }
        .frame(height: 10)
        .accessibilityLabel("Hotovo \(Int(progress * 100)) %, podle plánu \(Int(elapsed * 100)) %")
    }
}

private struct GoalDueRow: View {
    @Environment(AppStore.self) private var store
    let goal: Goal
    let action: () -> Void

    var body: some View {
        let review = goal.needsReview(on: store.today)
        Button(action: action) {
            HStack(spacing: 12) {
                GoalIconBadge(symbol: goal.symbol, colorHex: goal.colorHex, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(goal.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Text(review ? "Období skončilo, jak to dopadlo?" : "Jak to jde? Zabere to minutku.")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
                Spacer()
                Text(review ? "Vyhodnotit" : "Check-in")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(goal.color.onFilled)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(goal.color.filled, in: Capsule())
            }
            .padding(12)
            .glass(Theme.card, in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct FinishedGoalRow: View {
    let goal: Goal

    var body: some View {
        HStack(spacing: 12) {
            Text(goal.outcome?.emoji ?? "🏁").font(.title3)
                .frame(width: 36, height: 36)
                .background(goal.color.opacity(0.18), in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(goal.title).font(.subheadline.weight(.semibold))
                Text("\(goal.periodLabel) · \(goal.outcome?.czech ?? "")").font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(10)
        .glass(Theme.card, in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
    }
}

private struct GoalsEmptyState: View {
    @Environment(AppStore.self) private var store
    let start: (Goal) -> Void

    var body: some View {
        VStack(spacing: 14) {
            Text("🎯").font(.system(size: 60))
            Text("Tvoje předsevzetí").font(.title2.weight(.bold))
            Text("Roční i měsíční cíle, které se neodškrtávají každý den. Jednou týdně nebo měsíčně ti Nemo připomene krátký check-in a ukáže, jestli jsi na dobré cestě.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 8) {
                Text("Pro inspiraci").font(.headline)
                ForEach(Goals.templates.prefix(6), id: \.title) { template in
                    Button { start(GoalTemplates.apply(template, today: store.today)) } label: {
                        HStack(spacing: 10) {
                            GoalIconBadge(symbol: template.symbol, colorHex: template.colorHex, size: 32)
                            Text(template.title).foregroundStyle(.primary)
                            Spacer()
                            Text(template.horizon.czech).font(.caption).foregroundStyle(Theme.muted)
                        }
                        .padding(10)
                        .glass(Theme.card, in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            Button { start(Goal.new(horizon: .year, today: store.today)) } label: {
                Label("Vlastní cíl", systemImage: "plus")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .foregroundStyle(Theme.brand.onFilled)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.brand.filled)
        }
        .padding(.top, 20)
    }
}

enum GoalTemplates {
    /// A template made into a real goal for the current period.
    static func apply(_ template: Goal, today: LocalDate) -> Goal {
        var goal = Goal.new(title: template.title, horizon: template.horizon, today: today, cadence: template.cadence)
        goal.symbol = template.symbol
        goal.colorHex = template.colorHex
        goal.measure = template.measure
        goal.target = template.target
        goal.unit = template.unit
        goal.milestones = template.milestones.map { Goal.Milestone(title: $0.title) }
        return goal
    }
}

// MARK: - Detail

struct GoalDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let goalID: UUID
    @State private var editing: Goal? = nil
    @State private var checkingIn: Goal? = nil
    @State private var reviewing: Goal? = nil
    @State private var confirmDelete = false
    /// The step whose date is being picked.
    @State private var dating: Goal.Milestone? = nil
    @AppStorage(AppFeature.goalSplit.key) private var splitOn = true

    var body: some View {
        if let goal = store.goals.first(where: { $0.id == goalID }) {
            content(goal)
        } else {
            ContentUnavailableView("Cíl už neexistuje", systemImage: "target")
        }
    }

    private func content(_ goal: Goal) -> some View {
        let today = store.today
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GoalCard(goal: goal, today: today)

                if !goal.why.isEmpty {
                    Card {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "quote.opening").foregroundStyle(goal.color.readable)
                            Text(goal.why).font(.body.italic())
                        }
                    }
                }

                if let outcome = goal.outcome {
                    Card {
                        HStack {
                            Text("\(outcome.emoji) \(outcome.czech)").font(.headline)
                            Spacer()
                            Button("Vrátit mezi aktivní") { store.reopenGoal(goal) }.font(.subheadline)
                        }
                    }
                } else {
                    HStack(spacing: 10) {
                        Button { checkingIn = goal } label: {
                            Label("Check-in", systemImage: "checkmark.message.fill").frame(maxWidth: .infinity)
                                .foregroundStyle(goal.color.onFilled)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(goal.color.filled)
                        Button { reviewing = goal } label: {
                            Label("Vyhodnotit", systemImage: "flag.checkered").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(goal.color.readable)
                    }
                    .controlSize(.large)
                }

                if let perWeek = goal.neededPerWeek(on: today) {
                    Card {
                        Label("Aby to vyšlo, stačí zhruba \(Goal.format(perWeek)) \(goal.unit) týdně.", systemImage: "lightbulb.fill")
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                    }
                }

                if splitOn, !goal.isFinished, let split = goal.split(on: today) {
                    GoalSplitCard(goal: goal, split: split)
                }

                if goal.checkIns.count >= 1 {
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeader(title: goal.measure == .target ? "Průběh" : "Jak se dařilo",
                                          symbol: "chart.xyaxis.line", color: goal.color)
                            GoalChart(goal: goal)
                                .frame(height: 170)
                        }
                    }
                }

                if goal.measure == .milestones || !goal.milestones.isEmpty {
                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionHeader(title: "Kroky", symbol: "list.bullet", color: goal.color,
                                          trailing: "\(goal.milestones.filter(\.isDone).count)/\(goal.milestones.count)")
                            ForEach(goal.milestones) { milestone in
                                HStack(spacing: 10) {
                                Button { toggle(milestone, in: goal) } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: milestone.isDone ? "checkmark.circle.fill" : "circle")
                                            .font(.title3)
                                            .foregroundStyle(milestone.isDone ? goal.color : Theme.muted)
                                            .sparkleBurst(when: milestone.isDone, color: goal.color)
                                        Text(milestone.title)
                                            .strikethrough(milestone.isDone)
                                            .foregroundStyle(milestone.isDone ? Theme.muted : Theme.text)
                                            .multilineTextAlignment(.leading)
                                        Spacer(minLength: 0)
                                        if let done = milestone.doneOn {
                                            Text(CzechFormat.shortDate(done)).font(.caption).foregroundStyle(Theme.muted)
                                        }
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                if !milestone.isDone && !goal.isFinished {
                                    StepDateButton(due: milestone.dueOn, color: goal.color) { dating = milestone }
                                }
                                }
                                .frame(minHeight: 36)
                                .disabled(goal.isFinished)
                            }
                        }
                    }
                }

                if !goal.feelingCounts.isEmpty {
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeader(title: "Jak se dařilo", symbol: "heart.text.square.fill", color: goal.color)
                            TagBars(items: goal.feelingCounts.prefix(6).map { .init(tag: $0.tag, count: $0.count) }, color: goal.color)
                        }
                    }
                }

                if !goal.checkIns.isEmpty {
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeader(title: "Check-iny", symbol: "clock.arrow.circlepath", color: goal.color,
                                          trailing: goal.checkInStreak > 1 ? "🔥 \(goal.checkInStreak) v řadě" : nil)
                            ForEach(goal.checkIns.reversed()) { entry in
                                HStack(alignment: .top, spacing: 10) {
                                    Text(Goal.moods[entry.mood - 1]).font(.title2)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(CzechFormat.shortDate(entry.date)).font(.subheadline.weight(.semibold))
                                            if let value = entry.value, goal.measure == .target {
                                                Text("· \(Goal.format(value)) \(goal.unit)").font(.subheadline)
                                            }
                                            if let who = store.member(entry.memberID), store.members.count > 1 {
                                                MemberAvatar(member: who, size: 18)
                                            }
                                        }
                                        if let entryTags = entry.tags, !entryTags.isEmpty {
                                            Text(entryTags.joined(separator: " · "))
                                                .font(.caption)
                                                .foregroundStyle(goal.color.readable)
                                        }
                                        if !entry.note.isEmpty {
                                            Text(entry.note).font(.caption).foregroundStyle(Theme.muted)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Button(role: .destructive) { confirmDelete = true } label: {
                    Label("Smazat cíl", systemImage: "trash").frame(maxWidth: .infinity)
                }
                .padding(.top, 6)
            }
            .padding()
            .padding(.bottom, 80)
        }
        .background(SeaBackground())
        .navigationTitle(goal.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Upravit") { editing = goal }
            }
        }
        .sheet(item: $dating) { step in
            StepDateSheet(goal: goal, step: step) { setDate($0, of: step, in: goal) }
        }
        .confirmationDialog("Smazat „\(goal.title)“ i se všemi check-iny?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Smazat", role: .destructive) {
                store.deleteGoal(goal)
                dismiss()
            }
        }
        .sheet(item: $editing) { GoalEditor(goal: $0) }
        .sheet(item: $checkingIn) { GoalCheckInSheet(goal: $0) }
        .sheet(item: $reviewing) { GoalReviewSheet(goal: $0) }
    }

    private func setDate(_ day: LocalDate?, of milestone: Goal.Milestone, in goal: Goal) {
        var g = goal
        guard let i = g.milestones.firstIndex(where: { $0.id == milestone.id }) else { return }
        g.milestones[i].dueOn = day
        store.saveGoal(g)
    }

    private func toggle(_ milestone: Goal.Milestone, in goal: Goal) {
        var g = goal
        guard let i = g.milestones.firstIndex(where: { $0.id == milestone.id }) else { return }
        g.milestones[i].doneOn = g.milestones[i].isDone ? nil : store.today
        store.saveGoal(g)
    }
}

/// Number goals: the real line against the even pace (dashed). Others: the mood of each check-in.
private struct GoalChart: View {
    let goal: Goal

    private static var axis: some AxisContent {
        AxisMarks { _ in
            AxisGridLine()
            AxisTick()
            AxisValueLabel().foregroundStyle(Theme.muted)
        }
    }

    var body: some View {
        if goal.measure == .target, let target = goal.target {
            let points = [(goal.startsOn, goal.startValue)]
                + goal.checkIns.compactMap { entry in entry.value.map { (entry.date, $0) } }
            Chart {
                ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                    LineMark(x: .value("Den", point.0.startOfDay()), y: .value("Hodnota", point.1),
                             series: .value("Řada", "Skutečnost"))
                        .foregroundStyle(goal.color.readable)
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                    PointMark(x: .value("Den", point.0.startOfDay()), y: .value("Hodnota", point.1))
                        .foregroundStyle(goal.color.readable)
                }
                LineMark(x: .value("Den", goal.startsOn.startOfDay()), y: .value("Hodnota", goal.startValue),
                         series: .value("Řada", "Plán"))
                    .foregroundStyle(Theme.muted)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                LineMark(x: .value("Den", goal.endsOn.startOfDay()), y: .value("Hodnota", target),
                         series: .value("Řada", "Plán"))
                    .foregroundStyle(Theme.muted)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
            .chartXAxis { Self.axis }
            .chartYAxis { Self.axis }
            .chartXScale(domain: goal.startsOn.startOfDay()...goal.endsOn.startOfDay())
            .environment(\.locale, CzechFormat.locale)
        } else {
            Chart {
                ForEach(goal.checkIns) { entry in
                    BarMark(x: .value("Den", entry.date.startOfDay(), unit: .day), y: .value("Nálada", Double(entry.mood)))
                        .foregroundStyle(goal.gradient)
                        .cornerRadius(6)
                        .annotation(position: .top) { Text(Goal.moods[entry.mood - 1]).font(.caption) }
                }
            }
            .chartXAxis { Self.axis }
            .chartYScale(domain: 0...5.6)
            .chartYAxis(.hidden)
            .environment(\.locale, CzechFormat.locale)
        }
    }
}

// MARK: - Check-in

struct GoalCheckInSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let goal: Goal
    @State private var mood = 4
    @State private var value: Double = 0
    @State private var note = ""
    @State private var milestones: [Goal.Milestone] = []
    @State private var tags: Set<String> = []
    @State private var customTag = ""
    @State private var customTags: [String] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 8) {
                        GoalIconBadge(symbol: goal.symbol, colorHex: goal.colorHex, size: 64)
                        Text(goal.title).font(.title3.weight(.bold)).multilineTextAlignment(.center)
                        if !goal.why.isEmpty {
                            Text("„\(goal.why)“").font(.subheadline.italic()).foregroundStyle(Theme.muted)
                                .multilineTextAlignment(.center)
                        }
                    }

                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Jak to jde?").font(.headline)
                            HStack {
                                ForEach(1...5, id: \.self) { level in
                                    Button { withAnimation(.spring(duration: 0.3)) { mood = level } } label: {
                                        Text(Goal.moods[level - 1])
                                            .font(.system(size: mood == level ? 40 : 30))
                                            .opacity(mood == level ? 1 : 0.45)
                                            .frame(maxWidth: .infinity, minHeight: 50)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Nálada \(level) z 5")
                                }
                            }
                            .sensoryFeedback(.selection, trigger: mood)
                        }
                    }

                    if goal.measure == .target {
                        Card {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Kde jsi teď?").font(.headline)
                                HStack(spacing: 12) {
                                    Button { value = max(0, value - 1) } label: { Image(systemName: "minus.circle.fill") }
                                    TextField("0", value: $value, format: .number.locale(CzechFormat.locale), prompt: Theme.hint("0"))
                                        .keyboardType(.decimalPad)
                                        .multilineTextAlignment(.center)
                                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                                    Button { value += 1 } label: { Image(systemName: "plus.circle.fill") }
                                }
                                .font(.largeTitle)
                                .foregroundStyle(goal.color.readable)
                                Text("z \(Goal.format(goal.target ?? 0)) \(goal.unit) · minule \(Goal.format(goal.currentValue))")
                                    .font(.caption)
                                    .foregroundStyle(Theme.muted)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                    }

                    if !milestones.isEmpty {
                        Card {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Které kroky máš hotové?").font(.headline)
                                ForEach($milestones) { $milestone in
                                    Toggle(isOn: Binding(get: { milestone.isDone },
                                                         set: { milestone.doneOn = $0 ? (milestone.doneOn ?? store.today) : nil })) {
                                        Text(milestone.title)
                                    }
                                    .tint(goal.color)
                                }
                            }
                        }
                    }

                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(goal.measure == .feeling ? "Jak se daří?" : "Co k tomu?").font(.headline)
                            ForEach(allGroups, id: \.title) { group in
                            Text(group.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.muted)
                                .padding(.top, 4)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], alignment: .leading, spacing: 8) {
                                ForEach(group.options, id: \.self) { feeling in
                                    let on = tags.contains(feeling)
                                    Button {
                                        withAnimation(.spring(duration: 0.25)) {
                                            if on { tags.remove(feeling) } else { tags.insert(feeling) }
                                        }
                                    } label: {
                                        Text(feeling)
                                            .font(.subheadline)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.8)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                            .foregroundStyle(on ? goal.color.onFilled : Theme.text)
                                            .background(on ? AnyShapeStyle(goal.color.filled) : AnyShapeStyle(goal.color.opacity(0.12)),
                                                        in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            }
                            HStack {
                                TextField("Vlastní odpověď…", text: $customTag, prompt: Theme.hint("Vlastní odpověď…"))
                                    .onSubmit(addCustomTag)
                                Button(action: addCustomTag) { Image(systemName: "plus.circle.fill").font(.title3) }
                                    .disabled(customTag.trimmingCharacters(in: .whitespaces).isEmpty)
                                    .tint(goal.color)
                            }
                            .padding(.top, 4)
                        }
                        .sensoryFeedback(.selection, trigger: tags)
                    }

                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Poznámka").font(.headline)
                            TextField("Co se povedlo, co drhne…", text: $note, prompt: Theme.hint("Co se povedlo, co drhne…"), axis: .vertical)
                                .lineLimit(2...5)
                        }
                    }
                }
                .padding()
            }
            .background(SeaBackground())
            .navigationTitle("Check-in")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit") {
                        store.checkIn(goal, mood: mood, value: goal.measure == .target ? value : nil,
                                      note: note, milestones: milestones,
                                      tags: (Goal.feelings + customTags).filter { tags.contains($0) })
                        dismiss()
                    }
                    .bold()
                }
            }
            .onAppear {
                value = goal.currentValue
                milestones = goal.milestones
                // Own answers used before on this goal come back as options.
                customTags = goal.feelingCounts.map(\.tag).filter { !Goal.feelings.contains($0) }
                mood = goal.lastCheckIn?.mood ?? 4
            }
        }
    }
}

extension GoalCheckInSheet {
    /// The built-in groups plus "Moje" with own answers.
    fileprivate var allGroups: [(title: String, options: [String])] {
        var groups = Goal.feelingGroups
        if !customTags.isEmpty { groups.append((title: "Moje", options: customTags)) }
        return groups
    }

    fileprivate func addCustomTag() {
        let text = customTag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let tag = "💬 " + text
        if !customTags.contains(tag) { customTags.append(tag) }
        tags.insert(tag)
        customTag = ""
    }
}

// MARK: - Review

struct GoalReviewSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let goal: Goal
    @State private var outcome: Goal.Outcome = .achieved
    @State private var continueNext = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 6) {
                        Text("🏁").font(.system(size: 54))
                        Text("Jak dopadl cíl „\(goal.title)“?").font(.title3.weight(.bold)).multilineTextAlignment(.center)
                        Text("\(goal.periodLabel) · \(goal.progressText)").font(.subheadline).foregroundStyle(Theme.muted)
                    }
                    ForEach(Goal.Outcome.allCases, id: \.self) { option in
                        Button { withAnimation { outcome = option } } label: {
                            HStack(spacing: 12) {
                                Text(option.emoji).font(.title)
                                Text(option.czech).font(.headline)
                                Spacer()
                                if option == goal.suggestedOutcome {
                                    Text("Nemo by řekl").font(.caption).foregroundStyle(Theme.muted)
                                }
                                Image(systemName: outcome == option ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(outcome == option ? goal.color.readable : Theme.muted)
                                    .font(.title3)
                            }
                            .padding(14)
                            .glass(Theme.card, in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous)
                                .stroke(outcome == option ? goal.color : .clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                    }
                    Card {
                        Toggle(isOn: $continueNext) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Pokračovat i \(nextLabel)")
                                Text("Založí stejný cíl na další období.").font(.caption).foregroundStyle(Theme.muted)
                            }
                        }
                        .tint(goal.color)
                    }
                }
                .padding()
            }
            .background(SeaBackground())
            .navigationTitle("Vyhodnocení")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Hotovo") {
                        store.finishGoal(goal, outcome: outcome, continueNext: continueNext)
                        dismiss()
                    }
                    .bold()
                }
            }
            .onAppear {
                outcome = goal.suggestedOutcome
                continueNext = goal.horizon != .year && outcome != .achieved
            }
        }
    }

    private var nextLabel: String {
        switch goal.horizon {
        case .year: return "příští rok"
        case .quarter: return "další čtvrtletí"
        case .month: return "příští měsíc"
        }
    }
}

// MARK: - Editor

struct GoalEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var goal: Goal
    @State private var nextPeriod = false
    @State private var newStep = ""
    @State private var pickingSymbol = false
    /// The step whose date is being picked.
    @State private var dating: Goal.Milestone? = nil
    @AppStorage(AppFeature.goalSplit.key) private var splitOn = true
    /// Once an icon is picked by hand, the title no longer changes it.
    @State private var chosenByHand = false

    private var isNew: Bool { !store.goals.contains { $0.id == goal.id } }

    var body: some View {
        NavigationStack {
            NemoForm {
                if isNew {
                    NemoSection("Nápady") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Goals.templates, id: \.title) { template in
                                    Button { apply(template) } label: {
                                        Label(template.title, systemImage: template.symbol)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(template.color.onFilled)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(template.color.filled, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                    }
                }

                Section {
                    TextField("Co chceš dokázat?", text: $goal.title, prompt: Theme.hint("Co chceš dokázat?")).font(.title3)
                        .onChange(of: goal.title) { _, title in
                            if !chosenByHand, let symbol = Goals.suggestedSymbol(for: title) { goal.symbol = symbol }
                        }
                    TextField("Proč je to pro tebe důležité?", text: $goal.why, prompt: Theme.hint("Proč je to pro tebe důležité?"), axis: .vertical)
                        .lineLimit(1...3)
                }

                NemoSection("Vzhled") {
                    // No grid of icons (her wish): Nemo picks one from the goal's words.
                    // Tap the icon to choose another by hand.
                    Button { pickingSymbol = true } label: {
                        HStack(spacing: 14) {
                            GoalIconBadge(symbol: goal.symbol, colorHex: goal.colorHex, size: 56)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(chosenByHand ? "Vlastní ikonka" : "Ikonku vybírá Nemo podle názvu")
                                    .font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                                Text("Klepnutím ji změníš").font(.caption).foregroundStyle(Theme.muted)
                            }
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                    .sheet(isPresented: $pickingSymbol) {
                        GoalSymbolPicker(symbol: Binding(get: { goal.symbol },
                                                         set: { goal.symbol = $0; chosenByHand = true }),
                                         colorHex: goal.colorHex)
                    }
                    HStack {
                        ForEach(Goals.colors, id: \.self) { hex in
                            Button { goal.colorHex = hex } label: {
                                Circle().fill(Color(hex: hex))
                                    .frame(width: 28, height: 28)
                                    .overlay(Circle().stroke(.primary, lineWidth: goal.colorHex == hex ? 2.5 : 0).padding(-3))
                            }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity)
                        }
                    }
                }

                Section {
                    Picker("Období", selection: $goal.horizon) {
                        ForEach(Goal.Horizon.allCases, id: \.self) { Text($0.czech).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if isNew {
                        Picker("Kdy", selection: $nextPeriod) {
                            Text(thisLabel).tag(false)
                            Text(nextLabel).tag(true)
                        }
                    }
                    Picker("Check-in", selection: $goal.cadence) {
                        ForEach(Goal.Cadence.allCases, id: \.self) { Text($0.czech).tag($0) }
                    }
                } header: {
                    Text("Období").foregroundStyle(Theme.muted)
                } footer: {
                    Text("\(goal.periodLabel). Nemo se zeptá, jak to jde, \(goal.cadence == .weekly ? "jednou týdně" : "jednou měsíčně"); žádné denní odškrtávání.").foregroundStyle(Theme.muted)
                }

                Section {
                    Picker("Jak měřit", selection: $goal.measure) {
                        ForEach(Goal.Measure.allCases, id: \.self) { Text($0.czech).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    switch goal.measure {
                    case .target:
                        HStack {
                            Text("Cíl")
                            TextField("12", value: $goal.target, format: .number.locale(CzechFormat.locale), prompt: Theme.hint("12"))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                            TextField("jednotka", text: $goal.unit, prompt: Theme.hint("jednotka"))
                                .frame(maxWidth: 110)
                        }
                        HStack {
                            Text("Začínám na")
                            TextField("0", value: $goal.startValue, format: .number.locale(CzechFormat.locale), prompt: Theme.hint("0"))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                        }
                    case .milestones, .feeling:
                        EmptyView()
                    }
                    if goal.measure == .milestones {
                        ForEach($goal.milestones) { $step in
                            HStack(spacing: 10) {
                                TextField("Krok", text: $step.title, prompt: Theme.hint("Krok"))
                                if !step.isDone {
                                    StepDateButton(due: step.dueOn, color: goal.color) { dating = step }
                                }
                            }
                        }
                        .onDelete { goal.milestones.remove(atOffsets: $0) }
                        .onMove { goal.milestones.move(fromOffsets: $0, toOffset: $1) }
                        HStack {
                            TextField("Přidat krok", text: $newStep, prompt: Theme.hint("Přidat krok"))
                                .onSubmit(addStep)
                            Button(action: addStep) { Image(systemName: "plus.circle.fill") }
                                .disabled(newStep.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                } header: {
                    Text("Jak měřit").foregroundStyle(Theme.muted)
                } footer: {
                    Text(measureFooter).foregroundStyle(Theme.muted)
                }

                if store.members.count > 1 {
                    Section {
                        Toggle("Sdílet s domácností", isOn: $goal.shared)
                    } footer: {
                        Text(goal.shared ? "Cíl uvidí a check-in můžou udělat všichni v domácnosti."
                                         : "Cíl vidíš jen ty.").foregroundStyle(Theme.muted)
                    }
                }
            }
            .navigationTitle(isNew ? "Nový cíl" : "Upravit cíl")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit") {
                        if !newStep.trimmingCharacters(in: .whitespaces).isEmpty { addStep() }
                        store.saveGoal(goal)
                        dismiss()
                    }
                    .bold()
                    .disabled(goal.title.trimmingCharacters(in: .whitespaces).isEmpty || !isValid)
                }
            }
            .onChange(of: goal.horizon) { _, _ in if isNew { setPeriod() } }
            .onChange(of: nextPeriod) { _, _ in setPeriod() }
            .sheet(item: $dating) { step in
                StepDateSheet(goal: goal, step: step) { day in
                    if let i = goal.milestones.firstIndex(where: { $0.id == step.id }) { goal.milestones[i].dueOn = day }
                }
            }
        }
    }

    private var isValid: Bool {
        switch goal.measure {
        case .target: return (goal.target ?? 0) != goal.startValue
        case .milestones: return !goal.milestones.isEmpty || !newStep.trimmingCharacters(in: .whitespaces).isEmpty
        case .feeling: return true
        }
    }

    private var measureFooter: String {
        if goal.measure == .milestones { return goal.measure.detail + ". Krok s termínem se ukáže na Dnes." }
        guard splitOn, let split = goal.split(on: max(store.today, goal.startsOn)) else { return goal.measure.detail }
        let rest = split.parts.filter { $0.state != .past }.map { Goal.format($0.planned) }.joined(separator: " + ")
        return "Nemo to rozdělí na \(goal.horizon == .year ? "čtvrtletí" : "měsíce"): \(rest). Když se zpozdíš, zbytek přepočítá."
    }

    private var thisLabel: String {
        switch goal.horizon {
        case .year: return "Tento rok"
        case .quarter: return "Toto čtvrtletí"
        case .month: return "Tento měsíc"
        }
    }

    private var nextLabel: String {
        switch goal.horizon {
        case .year: return "Příští rok"
        case .quarter: return "Příští čtvrtletí"
        case .month: return "Příští měsíc"
        }
    }

    /// This period from today, or the whole next one.
    private func setPeriod() {
        let today = store.today
        if nextPeriod {
            let next = goal.horizon.nextPeriod(after: today)
            goal.startsOn = next.lowerBound
            goal.endsOn = next.upperBound
        } else {
            goal.startsOn = today
            goal.endsOn = goal.horizon.period(containing: today).upperBound
        }
        if goal.horizon == .month { goal.cadence = .weekly }
    }

    private func apply(_ template: Goal) {
        let applied = GoalTemplates.apply(template, today: store.today)
        goal.title = applied.title
        goal.symbol = applied.symbol
        goal.colorHex = applied.colorHex
        goal.horizon = applied.horizon
        goal.cadence = applied.cadence
        goal.measure = applied.measure
        goal.target = applied.target
        goal.unit = applied.unit
        goal.milestones = applied.milestones
        nextPeriod = false
        setPeriod()
        goal.cadence = applied.cadence
    }

    private func addStep() {
        let title = newStep.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        goal.milestones.append(Goal.Milestone(title: title))
        newStep = ""
    }
}

// MARK: - Today

/// On Today when a goal waits for its check-in or final review.
struct GoalsDueCard: View {
    @Environment(AppStore.self) private var store
    let goals: [Goal]
    @State private var checkingIn: Goal? = nil
    @State private var reviewing: Goal? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "target").foregroundStyle(Theme.habit)
                Text("Čas na check-in cílů").font(.headline)
            }
            ForEach(goals.prefix(3)) { goal in
                let review = goal.needsReview(on: store.today)
                Button {
                    if review { reviewing = goal } else { checkingIn = goal }
                } label: {
                    HStack(spacing: 10) {
                        GoalIconBadge(symbol: goal.symbol, colorHex: goal.colorHex, size: 28)
                        Text(goal.title).font(.subheadline).foregroundStyle(.primary)
                        Spacer()
                        Text(review ? "Vyhodnotit" : "Check-in")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(goal.color.readable)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .sheet(item: $checkingIn) { GoalCheckInSheet(goal: $0) }
        .sheet(item: $reviewing) { GoalReviewSheet(goal: $0) }
    }
}
