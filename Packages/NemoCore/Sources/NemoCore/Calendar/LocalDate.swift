import Foundation

/// A calendar day (year-month-day) with no time and no time zone.
///
/// Habits and occurrences are stored as `LocalDate`, so travelling to another
/// time zone or a daylight-saving switch never changes which day something
/// belongs to. All arithmetic runs on a fixed Gregorian calendar in UTC.
public struct LocalDate: Hashable, Codable, Comparable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        // Normalise through the calendar so that e.g. 2026-02-31 cannot exist.
        let comps = DateComponents(year: year, month: month, day: day)
        let date = LocalDate.utc.date(from: comps)!
        let n = LocalDate.utc.dateComponents([.year, .month, .day], from: date)
        self.year = n.year!
        self.month = n.month!
        self.day = n.day!
    }

    public init(_ year: Int, _ month: Int, _ day: Int) {
        self.init(year: year, month: month, day: day)
    }

    /// The calendar day that `date` falls on in `timeZone`.
    public init(date: Date, timeZone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    public static func today(timeZone: TimeZone = .current, now: Date = Date()) -> LocalDate {
        LocalDate(date: now, timeZone: timeZone)
    }

    static let utc: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        cal.firstWeekday = 2 // Monday
        return cal
    }()

    var utcDate: Date {
        LocalDate.utc.date(from: DateComponents(year: year, month: month, day: day))!
    }

    /// Start of this day in the given time zone (used for notifications and display).
    public func startOfDay(in timeZone: TimeZone = .current) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal.date(from: DateComponents(year: year, month: month, day: day))!
    }

    /// A moment on this day at the given wall-clock time.
    public func at(hour: Int, minute: Int, timeZone: TimeZone = .current) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    public func adding(days: Int) -> LocalDate {
        LocalDate(year: year, month: month, day: day + days)
    }

    /// Adds months, clamping the day to the last day of the target month
    /// (31 Jan + 1 month = 28/29 Feb).
    public func adding(months: Int, clampDay: Int? = nil) -> LocalDate {
        let total = (year * 12 + (month - 1)) + months
        let y = total / 12
        let m = total % 12 + 1
        let wanted = clampDay ?? day
        return LocalDate(year: y, month: m, day: min(wanted, LocalDate.daysInMonth(year: y, month: m)))
    }

    public func days(until other: LocalDate) -> Int {
        LocalDate.utc.dateComponents([.day], from: utcDate, to: other.utcDate).day!
    }

    /// Months between the first days of the two months (ignores the day).
    public func months(until other: LocalDate) -> Int {
        (other.year * 12 + other.month) - (year * 12 + month)
    }

    public var weekday: Weekday {
        Weekday(calendarWeekday: LocalDate.utc.component(.weekday, from: utcDate))
    }

    /// Monday of the week this day belongs to (ISO weeks).
    public var startOfWeek: LocalDate {
        adding(days: -weekday.isoIndex)
    }

    public var startOfMonth: LocalDate { LocalDate(year: year, month: month, day: 1) }

    public var endOfMonth: LocalDate {
        LocalDate(year: year, month: month, day: LocalDate.daysInMonth(year: year, month: month))
    }

    public var isLastDayOfMonth: Bool { day == LocalDate.daysInMonth(year: year, month: month) }

    public static func daysInMonth(year: Int, month: Int) -> Int {
        let start = LocalDate.utc.date(from: DateComponents(year: year, month: month, day: 1))!
        return LocalDate.utc.range(of: .day, in: .month, for: start)!.count
    }

    public static func < (lhs: LocalDate, rhs: LocalDate) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// All days from `self` through `end`, inclusive.
    public func through(_ end: LocalDate) -> [LocalDate] {
        guard self <= end else { return [] }
        return (0...days(until: end)).map { adding(days: $0) }
    }
}

public enum Weekday: Int, Codable, CaseIterable, Hashable, Sendable, Comparable {
    case monday = 0, tuesday, wednesday, thursday, friday, saturday, sunday

    /// `Calendar.component(.weekday)` uses 1 = Sunday … 7 = Saturday.
    public init(calendarWeekday: Int) {
        self = Weekday(rawValue: (calendarWeekday + 5) % 7)!
    }

    public var isoIndex: Int { rawValue }

    public static func < (lhs: Weekday, rhs: Weekday) -> Bool { lhs.rawValue < rhs.rawValue }

    public var shortCzech: String {
        ["Po", "Út", "St", "Čt", "Pá", "So", "Ne"][rawValue]
    }

    public var czech: String {
        ["pondělí", "úterý", "středa", "čtvrtek", "pátek", "sobota", "neděle"][rawValue]
    }
}
