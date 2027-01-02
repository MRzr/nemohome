import SwiftUI
import CoreTransferable
import UniformTypeIdentifiers
import NemoCore

/// Statistics on one simple page: a summary, habits with their streaks, and who did what at home.
struct StatisticsView: View {
    var body: some View {
        NavigationStack {
            StatisticsContent()
                .navigationTitle("Statistiky")
        }
    }
}

/// The statistics page without its own navigation, so it can also sit in a tab of Cíle
/// (iPhone: "Předsevzetí | Statistika", like "Členové | Místnosti" in Domov).
struct StatisticsContent: View {
    /// On a page with the scene at the top (Cíle).
    var onScene = false
    @Environment(AppStore.self) private var store
    @State private var isWide = false
    @State private var period = 30
    @AppStorage(AppFeature.aquarium.key) private var aquariumOn = true
    @AppStorage(AppFeature.weeklyReport.key) private var weeklyOn = true

    var body: some View {
        let today = store.today
        let start = today.adding(days: -(period - 1))
            Group {
                if isWide {
                    // Landscape: overview on the left; the aquarium on top of the wider right column
                    // (her wish), then habits and home.
                    HStack(alignment: .top, spacing: 24) {
                        ScrollView { overview(start: start, today: today, aquarium: false).padding().padding(.bottom, 80) }
                            .drivesSceneHeader()
                            .containerRelativeFrame(.horizontal) { width, _ in width * 0.4 }
                        ScrollView {
                            VStack(spacing: 16) {
                                if aquariumOn { AquariumCard() }
                                HabitsCard(start: start, today: today)
                                HomeCard(start: start, today: today)
                            }
                            .padding()
                            .padding(.bottom, 80)
                        }
                        .drivesSceneHeader()
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            // Upright: the aquarium first (her wish).
                            if aquariumOn { AquariumCard() }
                            overview(start: start, today: today, aquarium: false)
                            HabitsCard(start: start, today: today)
                            HomeCard(start: start, today: today)
                        }
                        .padding()
                        .padding(.bottom, 80)
                    }
                    .drivesSceneHeader()
                }
            }
            .tracksWideLayout($isWide)
            .background(SeaBackground())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: CSVFile(text: CSVExport.history(planner: store.planner, rooms: store.rooms,
                                                                    members: store.members)),
                              preview: SharePreview("NEMO home – historie.csv", image: Image(systemName: "tablecells"))) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Exportovat historii")
                    .tint(onScene ? Look.shared.sceneText : Theme.accent)
                }
            }
    }
}

extension StatisticsContent {
    /// The summary, the weekly report and shells.
    @ViewBuilder fileprivate func overview(start: LocalDate, today: LocalDate, aquarium: Bool = true) -> some View {
        VStack(spacing: 16) {
            // Month by default. Right above the numbers it changes: as a floating bar it lay over them.
            Picker("Období", selection: $period) {
                Text("Týden").tag(7)
                Text("Měsíc").tag(30)
                Text("Rok").tag(365)
            }
            .pickerStyle(.segmented)
            SummaryCard(start: start, today: today, period: period)
            if aquarium && aquariumOn { AquariumCard() }
            if weeklyOn {
            NavigationLink { WeeklyReportView() } label: {
                HStack {
                    Text("🐠 Týden s Nemem").font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                }
                .padding(14)
                .glass(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            }
            .buttonStyle(.plain)
            }
            ShellsCard()
        }
    }
}

/// Three big numbers and a cheerful line.
private struct SummaryCard: View {
    @Environment(AppStore.self) private var store
    let start: LocalDate
    let today: LocalDate
    let period: Int

    var body: some View {
        let habitRate = HabitStatsSection.average(store.activeHabits.compactMap {
            HabitStatsSection.rate($0, from: start, to: today, store: store)
        })
        let home = TaskStats.summary(planner: store.planner, kind: .home, from: start, through: today).done
        let habitsDone = store.planner.habitCompletions.filter { $0.status == .done && $0.date >= start && $0.date <= today }.count
        let total = home + habitsDone

        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(total == 0 ? "Zatím tu nic není" : "Hotovo \(total)× 🎉")
                            .font(.title2.bold())
                        Text(periodText).font(.subheadline).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    SwimmingFish(size: 44)
                }
                HStack(spacing: 10) {
                    bubble("🌱", CzechFormat.percent(habitRate), "návyky", Theme.habit)
                    bubble("🏠", "\(home)", "doma", Theme.home)
                    bubble("✅", "\(habitsDone)×", "splněné návyky", Theme.habit)
                }
            }
        }
    }

    private var periodText: String {
        switch period {
        case 7: "za posledních 7 dní"
        case 365: "za poslední rok"
        default: "za posledních 30 dní"
        }
    }

    private func bubble(_ emoji: String, _ value: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(emoji).font(.title3)
            Text(value).font(.title3.bold().monospacedDigit())
            Text(label).font(.caption).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Nemo's shell collection and badges.
private struct ShellsCard: View {
    @Environment(AppStore.self) private var store
    @State private var picked: Badge?

    var body: some View {
        let badges = store.badges
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("🐚").font(.largeTitle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(store.shells) \(Czech.plural(store.shells, "mušle", "mušle", "mušlí"))")
                            .font(.title3.bold().monospacedDigit())
                        Text("Za každý splněný úkol a návyk jedna. Odznaky: \(badges.filter(\.isEarned).count) z \(badges.count)")
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                    }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 10) {
                    ForEach(badges) { badge in
                        Button { picked = badge } label: {
                            VStack(spacing: 4) {
                                ZStack {
                                    Circle()
                                        .fill(badge.isEarned ? Theme.brand.opacity(0.18) : Theme.subtle)
                                        .frame(width: 50, height: 50)
                                    Circle()
                                        .trim(from: 0, to: badge.progress)
                                        .stroke(badge.isEarned ? Theme.brand : Theme.sea.opacity(0.6),
                                                style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                        .rotationEffect(.degrees(-90))
                                        .frame(width: 50, height: 50)
                                    Text(badge.emoji).font(.title2)
                                        .grayscale(badge.isEarned ? 0 : 1)
                                        .opacity(badge.isEarned ? 1 : 0.45)
                                }
                                Text(badge.title).font(.caption2).lineLimit(2).multilineTextAlignment(.center)
                                    .foregroundStyle(badge.isEarned ? Theme.text : Theme.muted)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(badge.title), \(badge.isEarned ? "získáno" : badge.detail)")
                    }
                }
            }
        }
        .alert(item: $picked) { badge in
            Alert(title: Text("\(badge.emoji) \(badge.title)"),
                  message: Text(badge.isEarned ? "Získáno! \(badge.detail)."
                                : "\(badge.detail). Hotovo \(Int(badge.progress * 100)) %."))
        }
    }
}

/// Every habit: streak and how regularly it was done. Tap for details.
private struct HabitsCard: View {
    @Environment(AppStore.self) private var store
    let start: LocalDate
    let today: LocalDate

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Návyky", symbol: "leaf.fill", color: Theme.habit)
                if store.activeHabits.isEmpty { EmptyHint(text: "Zatím žádné návyky 🌱") }
                ForEach(store.activeHabits) { habit in
                    let summary = store.habitSummary(habit)
                    let rate = HabitStatsSection.rate(habit, from: start, to: today, store: store)
                    NavigationLink { HabitStatsDetailView(habitID: habit.id) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                HabitIcon(icon: habit.emoji, color: Color(hex: habit.colorHex), font: .body)
                                Text(habit.name).foregroundStyle(.primary).lineLimit(1)
                                Spacer()
                                if summary.currentStreak > 0 {
                                    Text("🔥 \(HabitStatsSection.streakText(summary.currentStreak, summary.streakUnit))")
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(Theme.brand.readable)
                                }
                            }
                            HStack(spacing: 8) {
                                ProgressView(value: rate ?? 0).tint(Color(hex: habit.colorHex))
                                Text(CzechFormat.percent(rate)).font(.caption.monospacedDigit())
                                    .foregroundStyle(Theme.muted).frame(width: 40, alignment: .trailing)
                            }
                        }
                        .font(.subheadline)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Who did how much at home, and the busiest rooms.
private struct HomeCard: View {
    @Environment(AppStore.self) private var store
    let start: LocalDate
    let today: LocalDate

    var body: some View {
        let done = store.planner.occurrences.filter {
            $0.status == .done && $0.effectiveDate >= start && $0.effectiveDate <= today && store.task(for: $0)?.kind == .home
        }
        let perMember = store.activeMembers
            .map { m in (member: m, count: done.filter { $0.closedBy == m.id }.count) }
            // Only profiles that did something (old duplicates from before joining stay hidden).
            .filter { $0.count > 0 }
            .sorted { $0.count > $1.count }
        let maxCount = max(1, perMember.map(\.count).max() ?? 1)
        let perRoom = store.sortedRooms
            .map { r in (room: r, count: done.filter { store.task(for: $0)?.roomID == r.id }.count) }
            .filter { $0.count > 0 }
            .sorted { $0.count > $1.count }
            .prefix(3)

        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Domácnost", symbol: "house.fill", color: Theme.home,
                              trailing: done.isEmpty ? nil : "\(done.count)×")
                if done.isEmpty {
                    EmptyHint(text: "Zatím žádný splněný úkol doma 🧽")
                } else {
                    ForEach(perMember, id: \.member.id) { item in
                        HStack(spacing: 8) {
                            MemberAvatar(member: item.member, size: 26)
                            Text(item.member.displayName).lineLimit(1).frame(width: 80, alignment: .leading)
                            GeometryReader { geo in
                                Capsule()
                                    .fill(Color(hex: item.member.colorHex).gradient)
                                    .frame(width: max(6, geo.size.width * CGFloat(item.count) / CGFloat(maxCount)))
                            }
                            .frame(height: 10)
                            Text("\(item.count)×").font(.subheadline.monospacedDigit()).foregroundStyle(Theme.muted)
                                .frame(width: 36, alignment: .trailing)
                        }
                        .font(.subheadline)
                    }
                    if !perRoom.isEmpty {
                        Divider()
                        Text("Nejvíc se uklízelo").font(.caption).foregroundStyle(Theme.muted)
                        HStack(spacing: 8) {
                            ForEach(Array(perRoom), id: \.room.id) { item in
                                VStack(spacing: 4) {
                                    RoomIconBadge(room: item.room, size: 32)
                                    Text(item.room.name).font(.caption).lineLimit(1)
                                    Text("\(item.count)×").font(.caption2.monospacedDigit()).foregroundStyle(Theme.muted)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(Color(hex: item.room.colorHex).opacity(0.12),
                                            in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Shared helpers for habit numbers.
enum HabitStatsSection {
    /// Done / (done + missed) between two days; skipped and paused days don't count.
    @MainActor
    static func rate(_ habit: Habit, from: LocalDate, to: LocalDate, store: AppStore) -> Double? {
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
            Label(title, systemImage: symbol).font(.caption).foregroundStyle(color.readable)
            Text(value).font(.title2.bold().monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glass(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Habits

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
                            Text("Celkem splněno: \(summary.totalDone)×").font(.caption).foregroundStyle(Theme.muted)
                        }
                    }
                }
                .padding()
            }
            .background(SeaBackground())
            .navigationTitle(habit.name)
            .navigationBarTitleDisplayMode(.inline)
        } else {
            ContentUnavailableView("Návyk byl smazán", systemImage: "trash")
        }
    }
}
