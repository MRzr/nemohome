import Foundation

/// "Týden s Nemem": how the last 7 days went, what's lagging, and one tip.
public struct WeeklyReport: Hashable, Sendable {
    public struct Lagging: Hashable, Sendable {
        public let title: String
        /// Postponed, skipped or still overdue this week.
        public let times: Int
    }

    public let start: LocalDate
    public let end: LocalDate
    public let tasksDone: Int
    public let habitCheckIns: Int
    /// Habit success this week and the week before (nil when there was nothing to judge).
    public let habitRate: Double?
    public let previousHabitRate: Double?
    public let bestHabit: String?
    public let lagging: [Lagging]
    /// Household chores done per member name, most first.
    public let householdSplit: [(name: String, count: Int)]
    public let tip: String

    /// Identifies the week, e.g. for "already seen".
    public var key: String { "\(end)" }

    public static func == (a: WeeklyReport, b: WeeklyReport) -> Bool { a.key == b.key && a.tasksDone == b.tasksDone }
    public func hash(into h: inout Hasher) { h.combine(key) }

    /// The week ending on `end` (inclusive).
    public static func build(planner: Planner, members: [HouseholdMember], end: LocalDate) -> WeeklyReport {
        let start = end.adding(days: -6)
        let inWeek = planner.occurrences.filter { $0.effectiveDate >= start && $0.effectiveDate <= end }
        let done = inWeek.filter { $0.status == .done }
        let checkIns = planner.habitCompletions.filter { $0.status == .done && $0.date >= start && $0.date <= end }.count

        func habitRate(from: LocalDate, to: LocalDate) -> (Double?, [(String, Double)]) {
            var perHabit: [(String, Double)] = []
            var totalDone = 0, totalJudged = 0
            for habit in planner.habits where !habit.isArchived {
                var d = 0, j = 0
                for day in from.through(to) {
                    switch HabitStats.status(of: habit, on: day, today: end, completions: planner.habitCompletions) {
                    case .done: d += 1; j += 1
                    case .missed, .partial: j += 1
                    default: break
                    }
                }
                if j > 0 { perHabit.append((habit.name, Double(d) / Double(j))) }
                totalDone += d
                totalJudged += j
            }
            return (totalJudged > 0 ? Double(totalDone) / Double(totalJudged) : nil, perHabit)
        }
        let (rate, perHabit) = habitRate(from: start, to: end)
        let (previous, _) = habitRate(from: start.adding(days: -7), to: start.adding(days: -1))
        let best = perHabit.filter { $0.1 > 0 }.max { $0.1 < $1.1 }?.0

        var lagCounts: [UUID: Int] = [:]
        for occ in inWeek {
            var times = occ.postponeCount
            if occ.status == .skipped { times += 1 }
            if occ.isOverdue(today: end) { times += 1 }
            if times > 0 { lagCounts[occ.taskID, default: 0] += times }
        }
        let lagging = lagCounts.compactMap { id, times -> Lagging? in
            guard let task = planner.task(id), !task.isDeleted else { return nil }
            return Lagging(title: task.title, times: times)
        }.sorted { ($0.times, $1.title) > ($1.times, $0.title) }

        let names = Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0.displayName) })
        var split: [String: Int] = [:]
        for occ in done where planner.task(occ.taskID)?.kind == .home {
            if let who = occ.closedBy, let name = names[who] { split[name, default: 0] += 1 }
        }
        let householdSplit = split.map { (name: $0.key, count: $0.value) }.sorted { ($0.count, $1.name) > ($1.count, $0.name) }

        let tip: String
        if let worst = lagging.first, worst.times >= 2 {
            tip = "„\(worst.title)“ se tento týden \(worst.times)× posunul. Zkus mu dát pevný den, nebo ho dělat méně často."
        } else if let rate, rate < 0.5 {
            tip = "Návyky šly ztuha. Vyber si na příští týden jeden a soustřeď se jen na něj."
        } else if householdSplit.count > 1, let top = householdSplit.first, let low = householdSplit.last,
                  top.count >= max(3, low.count * 2) {
            let did = members.first { $0.displayName == top.name }?.past("udělal") ?? "udělal"
            tip = "Doma toho tento týden \(did) víc \(top.name). Zkuste příště použít „⚖️ Spravedlivě“."
        } else if done.isEmpty && checkIns == 0 {
            tip = "Tento týden byl klidný. Začni zítra jednou malou věcí. 🐠"
        } else {
            tip = "Skvělý týden! Odměň se něčím hezkým. 🎉"
        }

        return WeeklyReport(start: start, end: end, tasksDone: done.count, habitCheckIns: checkIns, habitRate: rate,
                            previousHabitRate: previous, bestHabit: best, lagging: Array(lagging.prefix(3)),
                            householdSplit: householdSplit, tip: tip)
    }

    /// The facts as short Czech sentences (shown as they are, and given to the AI to retell).
    public var facts: [String] {
        var lines: [String] = []
        lines.append("Splněno " + Czech.count(tasksDone, "úkol", "úkoly", "úkolů")
                     + " a " + Czech.count(habitCheckIns, "odškrtnutí návyku", "odškrtnutí návyků", "odškrtnutí návyků") + ".")
        if let habitRate {
            var line = "Návyky se dařily na \(Int((habitRate * 100).rounded())) %"
            if let previousHabitRate {
                let diff = Int(((habitRate - previousHabitRate) * 100).rounded())
                if diff > 0 { line += " (o \(diff) % víc než minule)" } else if diff < 0 { line += " (o \(-diff) % méně než minule)" }
            }
            lines.append(line + ".")
        }
        if let bestHabit { lines.append("Nejlépe šlo: \(bestHabit).") }
        if !lagging.isEmpty {
            lines.append("Vázne: " + Czech.list(lagging.map(\.title)) + ".")
        }
        if householdSplit.count > 1 {
            lines.append("Doma: " + householdSplit.map { "\($0.name) \($0.count)×" }.joined(separator: ", ") + ".")
        }
        return lines
    }

    /// Shown from Sunday until Monday evening.
    public static func isReportDay(_ day: LocalDate) -> Bool {
        day.weekday == .sunday || day.weekday == .monday
    }

    /// The week a report shown on `day` is about: it ends on the Sunday (today, or yesterday on Monday).
    public static func weekEnd(for day: LocalDate) -> LocalDate {
        day.weekday == .monday ? day.adding(days: -1) : day
    }
}
