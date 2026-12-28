import Foundation

/// A day the couple counts from: the start of the relationship or the wedding.
/// Shared with the household, so both iPhones and their widgets count the same.
public struct TogetherDate: Identifiable, Codable, Hashable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Identifiable, Sendable {
        case relationship, wedding

        public var id: Self { self }

        /// One record per kind with a fixed id: two iPhones setting the same date never make two.
        public var recordID: UUID {
            switch self {
            case .relationship: UUID(uuidString: "00000000-0000-0000-0000-0000000070E1")!
            case .wedding: UUID(uuidString: "00000000-0000-0000-0000-0000000070E2")!
            }
        }

        /// What the date is, in the editor.
        public var czech: String {
            switch self {
            case .relationship: "Začátek vztahu"
            case .wedding: "Svatba"
            }
        }

        /// What the number of days means ("3 245 dní spolu").
        public var counted: String {
            switch self {
            case .relationship: "spolu"
            case .wedding: "v manželství"
            }
        }

        public var emoji: String {
            switch self {
            case .relationship: "❤️"
            case .wedding: "💍"
            }
        }
    }

    public var kind: Kind
    public var date: LocalDate

    public var id: UUID { kind.recordID }

    public init(kind: Kind, date: LocalDate) {
        self.kind = kind
        self.date = date
    }

    /// Whole days since the date; the day itself is 0.
    public func days(on today: LocalDate) -> Int { max(0, date.days(until: today)) }

    /// "den", "dny" or "dní" for that many days.
    public func dayWord(on today: LocalDate) -> String { Czech.plural(days(on: today), "den", "dny", "dní") }

    /// Full years, months and days since the date.
    public func elapsed(on today: LocalDate) -> (years: Int, months: Int, days: Int) {
        guard today > date else { return (0, 0, 0) }
        var months = date.months(until: today)
        if date.adding(months: months) > today { months -= 1 }
        return (months / 12, months % 12, date.adding(months: months).days(until: today))
    }

    /// "8 let, 10 měsíců a 3 dny"; parts that are zero are left out.
    public func elapsedText(on today: LocalDate) -> String {
        let e = elapsed(on: today)
        var parts: [String] = []
        if e.years > 0 { parts.append(Czech.count(e.years, "rok", "roky", "let")) }
        if e.months > 0 { parts.append(Czech.count(e.months, "měsíc", "měsíce", "měsíců")) }
        if e.days > 0 { parts.append(Czech.count(e.days, "den", "dny", "dní")) }
        return parts.isEmpty ? "Dnes to začalo" : Czech.list(parts)
    }

    /// The next anniversary after today and how many years it will be.
    public func nextAnniversary(after today: LocalDate) -> (date: LocalDate, years: Int) {
        let years = elapsed(on: today).years + 1
        return (date.adding(months: years * 12), years)
    }

    /// The next round number of days after today: 100, 500, then every thousand.
    public func nextRoundDays(after today: LocalDate) -> (date: LocalDate, days: Int) {
        let now = days(on: today)
        let next = now < 100 ? 100 : now < 500 ? 500 : (now / 1000 + 1) * 1000
        return (date.adding(days: next), next)
    }
}

public extension [TogetherDate] {
    func first(_ kind: TogetherDate.Kind) -> TogetherDate? { first { $0.kind == kind } }

    /// Relationship first, then the wedding.
    var ordered: [TogetherDate] { TogetherDate.Kind.allCases.compactMap { first($0) } }
}
