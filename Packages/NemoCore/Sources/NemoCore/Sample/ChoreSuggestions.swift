import Foundation

/// Suggested household chores per room, offered in the room detail for one-tap adding.
public struct ChoreSuggestion: Hashable, Sendable, Identifiable {
    public enum Every: Hashable, Sendable {
        case days(Int)
        case weeks(Int)
        case months(Int)
        case timesPerWeek(Int)
    }

    public var id: String { title }
    public let title: String
    public let every: Every

    public init(_ title: String, _ every: Every) {
        self.title = title
        self.every = every
    }

    /// The chore's interval (2× a week becomes every 3 days, 3× a week every 2 days).
    public var interval: ChoreInterval {
        switch every {
        case .days(let n): return ChoreInterval(n, .days)
        case .weeks(let n): return ChoreInterval(n, .weeks)
        case .months(12): return ChoreInterval(1, .years)
        case .months(let n): return ChoreInterval(n, .months)
        case .timesPerWeek(let n): return ChoreInterval(max(1, 7 / max(1, n)), .days)
        }
    }

    /// The rule for a chore whose first date is `start`.
    public func rule(from start: LocalDate) -> RecurrenceRule { interval.rule(from: start) }

    public var czechInterval: String { interval.czech }

    public static func forRoom(named name: String) -> [ChoreSuggestion] {
        switch name {
        case "Kuchyně":
            return [.init("Vyčistit lednici", .months(1)), .init("Vyčistit troubu", .months(2)),
                    .init("Otřít kuchyňské skříňky", .months(1)), .init("Vyčistit kávovar", .weeks(1)),
                    .init("Vytřít podlahu", .timesPerWeek(2)), .init("Odvápnit rychlovarnou konvici", .months(1)),
                    .init("Vyčistit mikrovlnku", .weeks(2)), .init("Vyčistit filtr digestoře", .months(3)),
                    .init("Vyčistit myčku a její filtr", .months(1)), .init("Vynést koš", .days(2)),
                    .init("Vyměnit utěrky a houbičky", .weeks(1)), .init("Projít spíž a prošlé potraviny", .months(1))]
        case "Koupelna":
            return [.init("Vyčistit sprchový kout", .weeks(1)), .init("Vyčistit pračku", .months(1)),
                    .init("Vyčistit odpady", .months(1)), .init("Vydrhnout spáry", .months(3)),
                    .init("Umýt umyvadlo a baterie", .weeks(1)), .init("Vyčistit zrcadlo", .weeks(1)),
                    .init("Vyměnit ručníky", .weeks(1)), .init("Vyprat předložku", .weeks(2)),
                    .init("Odvápnit sprchovou hlavici", .months(2))]
        case "Toaleta":
            return [.init("Vyčistit záchod", .weeks(1)), .init("Doplnit toaletní papír", .weeks(1)),
                    .init("Umýt podlahu kolem WC", .weeks(1)), .init("Odvápnit nádržku", .months(3))]
        case "Ložnice":
            return [.init("Vyměnit povlečení", .weeks(1)), .init("Vysát matraci", .months(1)),
                    .init("Uklidit šatní skříň", .months(3)), .init("Otočit matraci", .months(3)),
                    .init("Vyprat polštáře a peřiny", .months(6)), .init("Utřít prach", .weeks(1))]
        case "Dětský pokoj":
            return [.init("Uklidit hračky", .days(1)), .init("Vyměnit povlečení", .weeks(1)),
                    .init("Vytřídit oblečení, ze kterého dítě vyrostlo", .months(3)),
                    .init("Umýt a dezinfikovat hračky", .months(1)), .init("Vysát koberec", .weeks(1))]
        case "Obývací pokoj":
            return [.init("Vysát", .timesPerWeek(2)), .init("Utřít prach", .weeks(1)), .init("Zalít květiny", .days(4)),
                    .init("Vysát gauč", .weeks(2)), .init("Umýt okna", .months(3)), .init("Vyprat záclony", .months(6))]
        case "Chodba":
            return [.init("Vytřít podlahu", .weeks(1)), .init("Uklidit botník", .months(1)),
                    .init("Vyprat rohožku", .months(1)), .init("Vynést tříděný odpad", .weeks(1))]
        case "Pracovna":
            return [.init("Uklidit pracovní stůl", .weeks(1)), .init("Utřít prach z elektroniky", .weeks(2)),
                    .init("Vytřídit papíry a dokumenty", .months(1)), .init("Zálohovat počítač", .months(1))]
        case "Technická místnost":
            return [.init("Zkontrolovat kotel / bojler", .months(12)), .init("Vyměnit filtr rekuperace", .months(3)),
                    .init("Odvzdušnit radiátory", .months(12)), .init("Zkontrolovat hasicí přístroj", .months(12))]
        case "Zahrada":
            return [.init("Posekat trávník", .days(10)), .init("Zalít záhony", .days(2)),
                    .init("Vyplít záhony", .weeks(2)), .init("Ostříhat živý plot", .months(3)),
                    .init("Pohrabat listí", .weeks(1))]
        case "Garáž":
            return [.init("Zamést garáž", .months(1)), .init("Zkontrolovat tlak v pneumatikách", .months(1)),
                    .init("Uklidit nářadí", .months(3)), .init("Vyluxovat auto", .months(1))]
        default:
            return [.init("Utřít prach", .weeks(1)), .init("Vysát", .weeks(1)), .init("Vytřít podlahu", .weeks(2)),
                    .init("Umýt okna", .months(3)), .init("Celkový úklid", .months(1))]
        }
    }
}
