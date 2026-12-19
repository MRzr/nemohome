import Foundation

public enum HabitDayStatus: String, Sendable, Hashable {
    case done
    /// Some but not all check-ins of a multi-check-in day (e.g. only the morning one).
    case partial
    case skipped
    case missed
    case paused
    /// Today, not yet done.
    case pending
    /// Before the start, after the end, a day the rule doesn't plan, or in the future.
    case notScheduled
}

public struct HabitSummary: Sendable, Hashable {
    public var currentStreak: Int
    public var longestStreak: Int
    /// 0…1, nil when there is nothing to judge yet.
    public var rate7: Double?
    public var rate30: Double?
    public var totalDone: Int
    /// "dní" for daily rules, "týdnů"/"měsíců" for quota rules.
    public var streakUnit: StreakUnit

    public enum StreakUnit: Sendable { case days, weeks, months }
}

/// Streaks and success rates. Skipped and paused days neither break nor extend a
/// streak and are left out of success rates; only a missed day counts against you.
public enum HabitStats {

    public static func status(of habit: Habit, on day: LocalDate, today: LocalDate,
                              completions: [HabitCompletion]) -> HabitDayStatus {
        let rule = habit.recurrence
        if day > today || day < rule.startDate { return .notScheduled }
        if let end = rule.endDate, day > end { return .notScheduled }
        if habit.isPaused(on: day) { return .paused }
        let checks = completions.filter { $0.habitID == habit.id && $0.date == day }

        if rule.isQuota {
            // Quota habits have no fixed days: a day is either done/skipped or simply empty.
            if checks.contains(where: { $0.status == .done }) { return .done }
            if checks.contains(where: { $0.status == .skipped }) { return .skipped }
            return day == today ? .pending : .notScheduled
        }
        guard RecurrenceEngine.isScheduled(day, rule: rule) else { return .notScheduled }

        let slots = max(1, habit.timesPerDay)
        let done = Set(checks.filter { $0.status == .done }.map(\.slot)).count
        let skipped = checks.contains { $0.status == .skipped }
        let missed = checks.contains { $0.status == .missed }
        if done >= slots { return .done }
        if missed { return .missed }
        if skipped { return .skipped }
        if day == today { return done > 0 ? .partial : .pending }
        return .missed
    }

    public static func summary(of habit: Habit, today: LocalDate, completions: [HabitCompletion]) -> HabitSummary {
        let mine = completions.filter { $0.habitID == habit.id }
        if let quota = habit.recurrence.quota {
            return quotaSummary(habit: habit, quota: quota, today: today, completions: mine)
        }
        let start = habit.recurrence.startDate
        guard start <= today else {
            return HabitSummary(currentStreak: 0, longestStreak: 0, rate7: nil, rate30: nil, totalDone: 0, streakUnit: .days)
        }
        let days = start.through(today)
        let statuses = days.map { status(of: habit, on: $0, today: today, completions: mine) }

        var longest = 0, run = 0
        for s in statuses {
            switch s {
            case .done: run += 1; longest = max(longest, run)
            case .missed: run = 0
            default: break
            }
        }
        var current = 0
        for s in statuses.reversed() {
            // Partial/pending only happen today: a running day doesn't break the streak.
            if s == .done { current += 1 } else if s == .missed { break }
        }

        func rate(last n: Int) -> Double? {
            let window = statuses.suffix(n)
            let done = window.filter { $0 == .done }.count
            // Today's pending/partial day is still running and not judged yet.
            let missed = window.filter { $0 == .missed }.count
            let total = done + missed
            return total > 0 ? Double(done) / Double(total) : nil
        }
        return HabitSummary(currentStreak: current, longestStreak: longest, rate7: rate(last: 7), rate30: rate(last: 30),
                            totalDone: statuses.filter { $0 == .done }.count, streakUnit: .days)
    }

    static func quotaSummary(habit: Habit, quota: (count: Int, period: RecurrenceRule.QuotaPeriod),
                             today: LocalDate, completions: [HabitCompletion]) -> HabitSummary {
        let start = habit.recurrence.startDate
        let doneDays = Set(completions.filter { $0.status == .done && $0.date >= start && $0.date <= today }.map(\.date))

        // Periods from the start through the current one.
        var periods: [(LocalDate, LocalDate)] = []
        var cursor = Planner.bounds(of: quota.period, containing: start).0
        while cursor <= today {
            let bounds = Planner.bounds(of: quota.period, containing: cursor)
            periods.append(bounds)
            cursor = bounds.1.adding(days: 1)
        }
        enum PeriodResult { case met, failed, running, paused }
        let results: [PeriodResult] = periods.map { p in
            let count = doneDays.filter { $0 >= p.0 && $0 <= p.1 }.count
            if count >= quota.count { return .met }
            if p.0.through(min(p.1, today)).allSatisfy({ habit.isPaused(on: $0) }) { return .paused }
            return p.1 >= today ? .running : .failed
        }
        var longest = 0, run = 0
        for r in results {
            if r == .met { run += 1; longest = max(longest, run) } else if r == .failed { run = 0 }
        }
        var current = 0
        for r in results.reversed() {
            if r == .met { current += 1 } else if r == .failed { break }
        }
        func rate(lastDays n: Int) -> Double? {
            let windowStart = today.adding(days: -(n - 1))
            var done = 0, needed = 0
            for (i, p) in periods.enumerated() where p.1 >= windowStart {
                let count = doneDays.filter { $0 >= max(p.0, windowStart) && $0 <= p.1 }.count
                switch results[i] {
                case .met, .failed:
                    done += min(count, quota.count)
                    needed += quota.count
                case .running, .paused:
                    break
                }
            }
            return needed > 0 ? Double(done) / Double(needed) : nil
        }
        return HabitSummary(currentStreak: current, longestStreak: longest, rate7: rate(lastDays: 7),
                            rate30: rate(lastDays: 30), totalDone: doneDays.count,
                            streakUnit: quota.period == .week ? .weeks : .months)
    }

    /// Success rate of every scheduled day in a window, for the statistics charts.
    public static func dailyRate(habits: [Habit], completions: [HabitCompletion], on day: LocalDate,
                                 today: LocalDate) -> Double? {
        var done = 0, judged = 0
        for habit in habits where !habit.isArchived {
            switch status(of: habit, on: day, today: today, completions: completions) {
            case .done: done += 1; judged += 1
            case .missed: judged += 1
            default: break
            }
        }
        return judged > 0 ? Double(done) / Double(judged) : nil
    }
}
