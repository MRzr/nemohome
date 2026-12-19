import Foundation

/// Turns what the camera recognised in a room (Vision labels such as "oven" or "window")
/// into household chore suggestions.
public enum PhotoChoreHints {
    /// Label fragments → chores. A label matches when it contains the fragment.
    static let table: [(fragments: [String], chores: [ChoreSuggestion])] = [
        (["oven", "stove", "cooktop"], [.init("Vyčistit troubu", .months(2)), .init("Umýt varnou desku", .weeks(1))]),
        (["refrigerator", "fridge"], [.init("Vyčistit lednici", .months(1))]),
        (["microwave"], [.init("Vyčistit mikrovlnku", .weeks(2))]),
        (["dishwasher"], [.init("Vyčistit filtr myčky", .months(1))]),
        (["sink", "faucet"], [.init("Vyčistit dřez a baterii", .weeks(1))]),
        (["range_hood", "hood"], [.init("Vyprat filtr digestoře", .months(3))]),
        (["window"], [.init("Umýt okna", .months(3))]),
        (["curtain", "drape", "blind"], [.init("Vyprat záclony a závěsy", .months(6))]),
        (["bathtub", "shower"], [.init("Vyčistit vanu / sprchu", .weeks(1))]),
        (["toilet"], [.init("Vyčistit záchod", .weeks(1))]),
        (["mirror"], [.init("Umýt zrcadla", .weeks(2))]),
        (["washing_machine", "washer", "laundry"], [.init("Vyčistit pračku", .months(2))]),
        (["bed", "pillow", "blanket"], [.init("Převléknout postel", .weeks(2)), .init("Otočit matraci", .months(6))]),
        (["sofa", "couch", "armchair"], [.init("Vysát gauč", .weeks(2))]),
        (["rug", "carpet"], [.init("Vyklepat / vysát koberec", .weeks(1))]),
        (["floor", "tile", "hardwood"], [.init("Vytřít podlahu", .weeks(1))]),
        (["plant", "flower", "houseplant"], [.init("Zalít kytky", .timesPerWeek(2))]),
        (["bookshelf", "shelf", "book"], [.init("Utřít prach z polic", .weeks(2))]),
        (["desk", "table", "computer", "monitor"], [.init("Uklidit a utřít stůl", .weeks(1))]),
        (["wardrobe", "closet", "clothing"], [.init("Protřídit šatník", .months(6))]),
        (["lamp", "chandelier", "light"], [.init("Utřít lampy a světla", .months(2))]),
        (["television", "tv", "screen"], [.init("Utřít prach z elektroniky", .weeks(2))]),
        (["trash", "garbage", "bin"], [.init("Vynést koš", .days(2))]),
        (["dog", "cat", "pet", "aquarium", "fish_tank"], [.init("Vyčistit misky a pelíšek", .weeks(1))]),
        (["car", "vehicle"], [.init("Vysát auto", .months(1))]),
    ]

    /// Suggestions for the recognised labels, most confident first, without duplicates and
    /// without chores the room already has.
    public static func suggestions(for labels: [String], existing: [String] = []) -> [ChoreSuggestion] {
        let known = Set(existing.map { $0.lowercased() })
        var seen = Set<String>()
        var result: [ChoreSuggestion] = []
        for label in labels.map({ $0.lowercased() }) {
            for row in table where row.fragments.contains(where: { label.contains($0) }) {
                for chore in row.chores where !known.contains(chore.title.lowercased()) && seen.insert(chore.title).inserted {
                    result.append(chore)
                }
            }
        }
        return result
    }
}
