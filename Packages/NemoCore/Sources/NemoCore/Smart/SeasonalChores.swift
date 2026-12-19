import Foundation

/// Once-a-year chores tied to a season: they come back in the same month every year.
public struct SeasonalChore: Identifiable, Hashable, Sendable {
    public var id: String { title }
    /// SF Symbol, same style as the room icons.
    public let symbol: String
    public let title: String
    public let month: Int
    public let day: Int

    public init(_ symbol: String, _ title: String, month: Int, day: Int = 1) {
        self.symbol = symbol
        self.title = title
        self.month = month
        self.day = day
    }

    public static let all: [SeasonalChore] = [
        .init("sparkles", "Jarní úklid", month: 3, day: 20),
        .init("window.vertical.closed", "Umýt okna (jaro)", month: 4, day: 10),
        .init("car", "Přezout na letní pneumatiky", month: 4, day: 1),
        .init("leaf", "Zasít a přesadit kytky", month: 4, day: 15),
        .init("tshirt", "Uklidit zimní oblečení", month: 5, day: 1),
        .init("fan", "Vyčistit klimatizaci / ventilátory", month: 6, day: 1),
        .init("heater.vertical", "Odvzdušnit radiátory", month: 9, day: 15),
        .init("window.vertical.closed", "Umýt okna (podzim)", month: 10, day: 1),
        .init("snowflake", "Přezout na zimní pneumatiky", month: 10, day: 15),
        .init("cloud.rain", "Vyčistit okapy", month: 11, day: 1),
        .init("gift", "Předvánoční úklid", month: 12, day: 10),
        .init("smoke", "Vyměnit baterie v hlásičích kouře", month: 1, day: 15),
    ]

    /// The next date of this chore on or after `today`.
    public func nextDate(after today: LocalDate) -> LocalDate {
        let thisYear = LocalDate(today.year, month, min(day, LocalDate.daysInMonth(year: today.year, month: month)))
        return thisYear >= today ? thisYear : LocalDate(today.year + 1, month, day)
    }

    /// Every year on the same day, whenever it was actually done.
    public func rule(today: LocalDate) -> RecurrenceRule {
        RecurrenceRule(frequency: .yearly(interval: 1, month: month, day: day), anchor: .schedule,
                       startDate: nextDate(after: today))
    }

    /// "v březnu", "v dubnu"…
    public var czechMonth: String {
        ["v lednu", "v únoru", "v březnu", "v dubnu", "v květnu", "v červnu", "v červenci", "v srpnu", "v září",
         "v říjnu", "v listopadu", "v prosinci"][month - 1]
    }
}
