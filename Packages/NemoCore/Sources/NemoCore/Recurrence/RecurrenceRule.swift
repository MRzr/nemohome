import Foundation

/// How a repeating task or habit is scheduled.
///
/// The rule is the *plan*. Concrete days are `TaskOccurrence`s (tasks) or
/// `HabitCompletion`s (habits); postponing or skipping one of them never
/// changes the rule.
public struct RecurrenceRule: Codable, Hashable, Sendable {
    public enum Frequency: Codable, Hashable, Sendable {
        /// Every `interval` days (1 = every day).
        case daily(interval: Int)
        /// Every `interval` weeks on the given weekdays. Empty set = the weekday of `startDate`.
        case weekly(interval: Int, weekdays: Set<Weekday>)
        /// Every `interval` months on the given day of month.
        case monthly(interval: Int, day: MonthDay)
        /// Every `interval` years on `month`/`day` (29 Feb falls back to 28 Feb).
        case yearly(interval: Int, month: Int, day: Int)
        /// N times per week, on any days.
        case timesPerWeek(Int)
        /// N times per month, on any days.
        case timesPerMonth(Int)
    }

    public enum MonthDay: Codable, Hashable, Sendable {
        /// A day number 1–31. Months that are shorter use their last day.
        case day(Int)
        /// The last day of the month.
        case last
        /// The n-th given weekday (n = 1…4, or -1 for the last one), e.g. "first Saturday".
        case weekday(ordinal: Int, Weekday)
    }

    /// Where the next date is counted from after an occurrence is completed.
    public enum Anchor: String, Codable, Hashable, Sendable, CaseIterable {
        /// Keep the fixed timetable (every Thursday stays every Thursday).
        case schedule
        /// Count the interval from the day it was actually done.
        case completion
    }

    public var frequency: Frequency
    public var anchor: Anchor
    public var startDate: LocalDate
    public var endDate: LocalDate?
    /// Optional preferred weekday: a computed date moves forward to the nearest such day.
    /// Used for "monthly, preferably on Saturday". Ignored for weekly rules, which name their days.
    public var preferredWeekday: Weekday?

    public init(
        frequency: Frequency,
        anchor: Anchor = .schedule,
        startDate: LocalDate,
        endDate: LocalDate? = nil,
        preferredWeekday: Weekday? = nil
    ) {
        self.frequency = frequency
        self.anchor = anchor
        self.startDate = startDate
        self.endDate = endDate
        self.preferredWeekday = preferredWeekday
    }

    // MARK: Convenience constructors matching the product's presets

    public static func everyDay(from start: LocalDate) -> RecurrenceRule {
        .init(frequency: .daily(interval: 1), startDate: start)
    }

    public static func everyDays(_ n: Int, from start: LocalDate, anchor: Anchor = .schedule) -> RecurrenceRule {
        .init(frequency: .daily(interval: n), anchor: anchor, startDate: start)
    }

    public static func weekly(on days: Set<Weekday>, every n: Int = 1, from start: LocalDate) -> RecurrenceRule {
        .init(frequency: .weekly(interval: n, weekdays: days), startDate: start)
    }

    public static func monthly(every n: Int = 1, day: MonthDay, from start: LocalDate,
                               anchor: Anchor = .schedule, preferred: Weekday? = nil) -> RecurrenceRule {
        .init(frequency: .monthly(interval: n, day: day), anchor: anchor, startDate: start, preferredWeekday: preferred)
    }

    public static func yearly(from start: LocalDate) -> RecurrenceRule {
        .init(frequency: .yearly(interval: 1, month: start.month, day: start.day), startDate: start)
    }

    /// True for quota rules ("3× per week") that have no fixed days.
    public var isQuota: Bool {
        switch frequency {
        case .timesPerWeek, .timesPerMonth: return true
        default: return false
        }
    }

    public var quota: (count: Int, period: QuotaPeriod)? {
        switch frequency {
        case .timesPerWeek(let n): return (n, .week)
        case .timesPerMonth(let n): return (n, .month)
        default: return nil
        }
    }

    public enum QuotaPeriod: Sendable { case week, month }
}

// MARK: - Human readable (Czech)

extension RecurrenceRule {
    public var czechDescription: String {
        var text: String
        switch frequency {
        case .daily(let n):
            text = n == 1 ? "Každý den" : (2...4).contains(n) ? "Každé \(n) dny" : "Každých \(n) dní"
        case .weekly(let n, let days):
            let names = days.sorted().map(\.shortCzech).joined(separator: ", ")
            let dayText = names.isEmpty ? startDate.weekday.czech : names
            switch n {
            case 1: text = days.count == 7 ? "Každý den" : "Každý týden (\(dayText))"
            case 2...4: text = "Každé \(n) týdny (\(dayText))"
            default: text = "Každých \(n) týdnů (\(dayText))"
            }
        case .monthly(let n, let day):
            let dayText: String
            switch day {
            case .day(let d): dayText = "\(d)."
            case .last: dayText = "poslední den"
            case .weekday(let o, let w): dayText = (o == -1 ? "poslední" : "\(o).") + " " + w.czech
            }
            switch n {
            case 1: text = "Jednou měsíčně (\(dayText))"
            case 2, 3, 4: text = "Každé \(n) měsíce (\(dayText))"
            case 12: text = "Jednou ročně"
            default: text = "Každých \(n) měsíců (\(dayText))"
            }
        case .yearly(let n, let m, let d):
            text = n == 1 ? "Jednou ročně (\(d). \(m).)" : "Každé \(n) roky (\(d). \(m).)"
        case .timesPerWeek(let n):
            text = "\(n)× týdně"
        case .timesPerMonth(let n):
            text = "\(n)× měsíčně"
        }
        if let p = preferredWeekday, !isWeekly { text += ", nejlépe \(p.czech)" }
        if anchor == .completion { text += ", počítá se od splnění" }
        return text
    }

    var isWeekly: Bool {
        if case .weekly = frequency { return true }
        return false
    }
}
