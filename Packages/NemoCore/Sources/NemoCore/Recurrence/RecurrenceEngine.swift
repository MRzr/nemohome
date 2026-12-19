import Foundation

/// Pure date logic for recurrence rules. No storage, no UI, fully unit tested.
public enum RecurrenceEngine {

    // MARK: - Fixed timetable

    /// Every scheduled day of a fixed rule within `from...through` (inclusive).
    /// Quota rules ("3× per week") have no fixed days and return an empty list.
    public static func dates(of rule: RecurrenceRule, from: LocalDate, through: LocalDate) -> [LocalDate] {
        guard from <= through else { return [] }
        var result: [LocalDate] = []
        var iterator = CycleIterator(rule: rule, near: from)
        while let date = iterator.next() {
            if date > through { break }
            if date >= from { result.append(date) }
        }
        return result
    }

    /// First scheduled day on or after `date`, or nil when the rule has ended.
    public static func firstDate(onOrAfter date: LocalDate, rule: RecurrenceRule) -> LocalDate? {
        var iterator = CycleIterator(rule: rule, near: date)
        while let candidate = iterator.next() {
            if candidate >= date { return candidate }
        }
        return nil
    }

    /// First scheduled day strictly after `date`.
    public static func firstDate(after date: LocalDate, rule: RecurrenceRule) -> LocalDate? {
        firstDate(onOrAfter: date.adding(days: 1), rule: rule)
    }

    public static func isScheduled(_ day: LocalDate, rule: RecurrenceRule) -> Bool {
        if rule.isQuota {
            return day >= rule.startDate && (rule.endDate.map { day <= $0 } ?? true)
        }
        return firstDate(onOrAfter: day, rule: rule) == day
    }

    // MARK: - Next occurrence after closing one

    public enum CloseAction: Sendable { case completed, skipped }

    /// The date of the next occurrence once the current one is completed or skipped.
    ///
    /// - `scheduledDate`: the occurrence's original planned day (not the postponed one).
    /// - `closedOn`: the day the user completed or skipped it.
    /// - `doneInPeriod`: for quota rules, how many times it is done in the current
    ///   week/month *including* this completion.
    ///
    /// Rules of the product spec:
    /// - Skipping always follows the original timetable.
    /// - Completing follows the timetable (anchor = schedule) or counts from the
    ///   day of completion (anchor = completion).
    /// - Postponing never calls this; it only moves the current occurrence.
    public static func nextDate(
        rule: RecurrenceRule,
        scheduledDate: LocalDate,
        closedOn: LocalDate,
        action: CloseAction,
        doneInPeriod: Int = 0
    ) -> LocalDate? {
        let next: LocalDate?
        if let quota = rule.quota {
            next = nextQuotaDate(quota: quota, closedOn: closedOn, doneInPeriod: doneInPeriod, action: action)
        } else if rule.anchor == .completion {
            let reference = action == .completed ? closedOn : scheduledDate
            var candidate = adding(intervalOf: rule, to: reference)
            // A skipped, long-overdue item must not land in the past again.
            while candidate <= closedOn && action == .skipped {
                candidate = adding(intervalOf: rule, to: candidate)
            }
            next = candidate
        } else {
            // Completing early keeps the next slot; completing late jumps to the next future slot.
            next = firstDate(after: max(scheduledDate, closedOn), rule: rule)
        }
        guard let next else { return nil }
        if let end = rule.endDate, next > end { return nil }
        return next
    }

    /// Adds one interval of the rule to `date` (completion-anchored rules).
    static func adding(intervalOf rule: RecurrenceRule, to date: LocalDate) -> LocalDate {
        let raw: LocalDate
        switch rule.frequency {
        case .daily(let n):
            raw = date.adding(days: max(1, n))
        case .weekly(let n, let days):
            let plain = date.adding(days: 7 * max(1, n))
            if days.isEmpty { return plain }
            // Move forward to the nearest of the named weekdays.
            let shift = (0..<7).first { days.contains(plain.adding(days: $0).weekday) } ?? 0
            return plain.adding(days: shift)
        case .monthly(let n, _):
            raw = date.adding(months: max(1, n))
        case .yearly(let n, _, _):
            raw = date.adding(months: 12 * max(1, n))
        case .timesPerWeek, .timesPerMonth:
            raw = date.adding(days: 1)
        }
        return shiftToPreferred(raw, rule: rule)
    }

    static func nextQuotaDate(
        quota: (count: Int, period: RecurrenceRule.QuotaPeriod),
        closedOn: LocalDate,
        doneInPeriod: Int,
        action: CloseAction
    ) -> LocalDate {
        let periodEnd: LocalDate
        switch quota.period {
        case .week: periodEnd = closedOn.startOfWeek.adding(days: 6)
        case .month: periodEnd = closedOn.endOfMonth
        }
        // Still short of the quota → offer it again tomorrow, if tomorrow is still in this period.
        if action == .completed, doneInPeriod >= quota.count {
            return periodEnd.adding(days: 1)
        }
        let tomorrow = closedOn.adding(days: 1)
        return tomorrow
    }

    static func shiftToPreferred(_ date: LocalDate, rule: RecurrenceRule) -> LocalDate {
        guard let preferred = rule.preferredWeekday, cycleLengthIsAtLeastAWeek(rule) else { return date }
        let shift = (preferred.rawValue - date.weekday.rawValue + 7) % 7
        return date.adding(days: shift)
    }

    static func cycleLengthIsAtLeastAWeek(_ rule: RecurrenceRule) -> Bool {
        switch rule.frequency {
        case .daily(let n): return n >= 7
        case .weekly: return false
        case .monthly, .yearly: return true
        case .timesPerWeek, .timesPerMonth: return false
        }
    }

    // MARK: - Month day resolution

    static func resolve(_ monthDay: RecurrenceRule.MonthDay, year: Int, month: Int) -> LocalDate {
        let last = LocalDate.daysInMonth(year: year, month: month)
        switch monthDay {
        case .day(let d):
            return LocalDate(year, month, min(max(1, d), last))
        case .last:
            return LocalDate(year, month, last)
        case .weekday(let ordinal, let weekday):
            if ordinal < 0 {
                let end = LocalDate(year, month, last)
                let back = (end.weekday.rawValue - weekday.rawValue + 7) % 7
                return end.adding(days: -back)
            }
            let first = LocalDate(year, month, 1)
            let forward = (weekday.rawValue - first.weekday.rawValue + 7) % 7
            let candidate = first.adding(days: forward + 7 * (max(1, ordinal) - 1))
            // A 5th weekday that doesn't exist falls back to the last one.
            return candidate.month == month ? candidate : candidate.adding(days: -7)
        }
    }
}

// MARK: - Cycle iterator

/// Walks the fixed timetable of a rule in ascending order, starting from the cycle
/// that contains `near` (so long-running rules don't iterate from their start date).
struct CycleIterator {
    let rule: RecurrenceRule
    private var cycle: Int
    private var buffer: [LocalDate] = []
    private var exhausted = false
    private var lastEmitted: LocalDate?
    private var emptyCycles = 0

    init(rule: RecurrenceRule, near date: LocalDate) {
        self.rule = rule
        let start = rule.startDate
        // Start one cycle early so a preferred-weekday shift can't skip a date.
        switch rule.frequency {
        case .daily(let n):
            cycle = max(0, start.days(until: date) / max(1, n) - 1)
        case .weekly(let n, _):
            cycle = max(0, start.startOfWeek.days(until: date) / (7 * max(1, n)) - 1)
        case .monthly(let n, _):
            cycle = max(0, start.months(until: date) / max(1, n) - 1)
        case .yearly(let n, _, _):
            cycle = max(0, (date.year - start.year) / max(1, n) - 1)
        case .timesPerWeek, .timesPerMonth:
            cycle = 0
            exhausted = true
        }
    }

    mutating func next() -> LocalDate? {
        while buffer.isEmpty {
            if exhausted { return nil }
            buffer = datesForCurrentCycle()
            cycle += 1
            if buffer.isEmpty {
                emptyCycles += 1
                if emptyCycles > 1000 { exhausted = true }
            } else {
                emptyCycles = 0
            }
        }
        let date = buffer.removeFirst()
        if let end = rule.endDate, date > end {
            exhausted = true
            buffer.removeAll()
            return nil
        }
        lastEmitted = date
        return date
    }

    private func datesForCurrentCycle() -> [LocalDate] {
        let start = rule.startDate
        var dates: [LocalDate]
        switch rule.frequency {
        case .daily(let n):
            dates = [start.adding(days: cycle * max(1, n))]
        case .weekly(let n, let weekdays):
            let week = start.startOfWeek.adding(days: cycle * 7 * max(1, n))
            let days = weekdays.isEmpty ? [start.weekday] : weekdays.sorted()
            dates = days.map { week.adding(days: $0.rawValue) }
        case .monthly(let n, let monthDay):
            let month = start.startOfMonth.adding(months: cycle * max(1, n))
            dates = [RecurrenceEngine.resolve(monthDay, year: month.year, month: month.month)]
        case .yearly(let n, let m, let d):
            let year = start.year + cycle * max(1, n)
            dates = [LocalDate(year, m, min(d, LocalDate.daysInMonth(year: year, month: m)))]
        case .timesPerWeek, .timesPerMonth:
            dates = []
        }
        return dates
            .filter { $0 >= start }
            .map { RecurrenceEngine.shiftToPreferred($0, rule: rule) }
            .filter { lastEmitted == nil || $0 > lastEmitted! }
    }
}
