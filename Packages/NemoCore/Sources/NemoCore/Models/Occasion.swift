import Foundation

/// A birthday, name day or anniversary the household wants to remember, with a gift idea
/// that can go straight to the shopping list. Shared with the household.
public struct Occasion: Identifiable, Codable, Hashable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Sendable {
        case birthday, nameday, anniversary, other

        public var czech: String {
            switch self {
            case .birthday: "Narozeniny"
            case .nameday: "Svátek"
            case .anniversary: "Výročí"
            case .other: "Jiná událost"
            }
        }

        public var emoji: String {
            switch self {
            case .birthday: "🎂"
            case .nameday: "🌸"
            case .anniversary: "💞"
            case .other: "⭐️"
            }
        }
    }

    public var id: UUID
    /// Whose birthday / name day, or what the anniversary is ("Svatba").
    public var name: String
    public var kind: Kind
    public var month: Int
    public var day: Int
    /// Year it started (birth, wedding); optional, gives the age / number of years.
    public var year: Int?
    public var giftIdea: String
    public var createdBy: UUID?

    public init(id: UUID = UUID(), name: String, kind: Kind, month: Int, day: Int, year: Int? = nil,
                giftIdea: String = "", createdBy: UUID? = nil) {
        self.id = id
        self.name = name
        self.kind = kind
        self.month = month
        self.day = day
        self.year = year
        self.giftIdea = giftIdea
        self.createdBy = createdBy
    }

    /// The date in a given year (29 February falls on the 28th in other years).
    public func date(in year: Int) -> LocalDate {
        LocalDate(year, month, min(day, LocalDate.daysInMonth(year: year, month: month)))
    }

    /// The next time it comes, today included.
    public func next(after today: LocalDate) -> LocalDate {
        let thisYear = date(in: today.year)
        return thisYear < today ? date(in: today.year + 1) : thisYear
    }

    /// How many years it will be on that date ("35." birthday, 10 years married).
    public func years(on date: LocalDate) -> Int? {
        guard let year, date.year > year else { return nil }
        return date.year - year
    }

    /// "Dnes má Matěj narozeniny (35.)", "Za týden je výročí: Svatba (10 let)".
    public func sentence(when: String, on date: LocalDate) -> String {
        let years = years(on: date)
        switch kind {
        case .birthday:
            return "\(when) má \(name) narozeniny" + (years.map { " (\($0).)" } ?? "")
        case .nameday:
            return "\(when) má \(name) svátek"
        case .anniversary:
            return "\(when) je výročí: \(name)" + (years.map { " (" + Czech.count($0, "rok", "roky", "let") + ")" } ?? "")
        case .other:
            return "\(when): \(name)"
        }
    }

    /// "Dnes", "Zítra", "Za 3 dny", "Za týden".
    public static func when(daysLeft: Int) -> String {
        switch daysLeft {
        case 0: "Dnes"
        case 1: "Zítra"
        case 7: "Za týden"
        default: "Za " + Czech.count(daysLeft, "den", "dny", "dní")
        }
    }
}

public enum Occasions {
    /// Coming up within `days` (today included), soonest first.
    public static func upcoming(_ occasions: [Occasion], today: LocalDate, within days: Int = 7)
        -> [(occasion: Occasion, date: LocalDate, daysLeft: Int)] {
        occasions.map { o -> (Occasion, LocalDate, Int) in
            let next = o.next(after: today)
            return (o, next, today.days(until: next))
        }
        .filter { $0.2 <= days }
        .sorted { ($0.2, $0.0.name) < ($1.2, $1.0.name) }
        .map { (occasion: $0.0, date: $0.1, daysLeft: $0.2) }
    }

    /// All of them in the order they come, from today.
    public static func sorted(_ occasions: [Occasion], today: LocalDate) -> [Occasion] {
        occasions.sorted { (today.days(until: $0.next(after: today)), $0.name) < (today.days(until: $1.next(after: today)), $1.name) }
    }
}
