import Foundation

/// The only repetition a household chore needs: "every N days / weeks / months / years",
/// counted from the day it was last done.
public struct ChoreInterval: Hashable, Sendable {
    public enum Unit: String, CaseIterable, Hashable, Sendable {
        case days, weeks, months, years
    }

    public var count: Int
    public var unit: Unit

    public init(_ count: Int, _ unit: Unit) {
        self.count = max(1, count)
        self.unit = unit
    }

    /// A rule whose first date is `start`; each completion moves the next date one interval
    /// after the day it was actually done.
    public func rule(from start: LocalDate) -> RecurrenceRule {
        let frequency: RecurrenceRule.Frequency = switch unit {
        case .days: .daily(interval: count)
        case .weeks: .weekly(interval: count, weekdays: [])
        case .months: .monthly(interval: count, day: .day(start.day))
        case .years: .yearly(interval: count, month: start.month, day: start.day)
        }
        return RecurrenceRule(frequency: frequency, anchor: .completion, startDate: start)
    }

    /// The closest interval for any existing rule (older chores may use richer rules).
    public init(rule: RecurrenceRule) {
        switch rule.frequency {
        case .daily(let n): self.init(n, .days)
        case .weekly(let n, let days) where days.count <= 1: self.init(n, .weeks)
        case .weekly(let n, let days): self.init(max(1, 7 * n / days.count), .days)
        case .monthly(let n, _): self.init(n, .months)
        case .yearly(let n, _, _): self.init(n, .years)
        case .timesPerWeek(let n): self.init(max(1, 7 / max(1, n)), .days)
        case .timesPerMonth(let n): self.init(max(1, 30 / max(1, n)), .days)
        }
    }

    /// "Každý den", "Každé 2 týdny", "Každých 5 měsíců", "Každý rok".
    public var czech: String {
        let noun: String = switch unit {
        case .days: count == 1 ? "den" : Czech.plural(count, "den", "dny", "dní")
        case .weeks: count == 1 ? "týden" : Czech.plural(count, "týden", "týdny", "týdnů")
        case .months: count == 1 ? "měsíc" : Czech.plural(count, "měsíc", "měsíce", "měsíců")
        case .years: count == 1 ? "rok" : Czech.plural(count, "rok", "roky", "let")
        }
        if count == 1 { return "Každý " + noun }
        return Czech.plural(count, "Každý", "Každé", "Každých") + " \(count) " + noun
    }

    public static func unitName(_ unit: Unit, count: Int) -> String {
        switch unit {
        case .days: Czech.plural(count, "den", "dny", "dní")
        case .weeks: Czech.plural(count, "týden", "týdny", "týdnů")
        case .months: Czech.plural(count, "měsíc", "měsíce", "měsíců")
        case .years: Czech.plural(count, "rok", "roky", "let")
        }
    }
}
