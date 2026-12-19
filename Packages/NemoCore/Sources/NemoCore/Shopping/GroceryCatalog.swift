import Foundation

/// Common Czech groceries with an icon and an aisle, used to fill in new items and to suggest
/// names while typing. Matching ignores case and accents and also works on word stems
/// ("rohlíky", "rohlík" → bakery 🥐).
public enum GroceryCatalog {
    public struct Entry: Hashable, Sendable {
        public let name: String
        public let emoji: String
        public let category: GroceryCategory
    }

    public static let entries: [Entry] = {
        let raw: [(GroceryCategory, [(String, String)])] = [
            (.produce, [("Jablka", "🍎"), ("Banány", "🍌"), ("Hrušky", "🍐"), ("Pomeranče", "🍊"), ("Mandarinky", "🍊"),
                        ("Citrony", "🍋"), ("Hroznové víno", "🍇"), ("Jahody", "🍓"), ("Borůvky", "🫐"), ("Meloun", "🍉"),
                        ("Kiwi", "🥝"), ("Avokádo", "🥑"), ("Rajčata", "🍅"), ("Okurka", "🥒"), ("Paprika", "🫑"),
                        ("Mrkev", "🥕"), ("Brambory", "🥔"), ("Cibule", "🧅"), ("Česnek", "🧄"), ("Salát", "🥬"),
                        ("Brokolice", "🥦"), ("Cuketa", "🥒"), ("Žampiony", "🍄"), ("Kukuřice", "🌽"), ("Špenát", "🥬"),
                        ("Zázvor", "🫚"), ("Bylinky", "🌿")]),
            (.bakery, [("Chléb", "🍞"), ("Rohlíky", "🥖"), ("Bageta", "🥖"), ("Croissant", "🥐"), ("Toustový chléb", "🍞"),
                       ("Kaiserky", "🥯"), ("Koláče", "🥮"), ("Tortilly", "🫓")]),
            (.dairy, [("Mléko", "🥛"), ("Vejce", "🥚"), ("Máslo", "🧈"), ("Jogurt", "🥛"), ("Tvaroh", "🥣"),
                      ("Smetana", "🥛"), ("Zakysaná smetana", "🥛"), ("Kefír", "🥛"), ("Mascarpone", "🥣")]),
            (.meat, [("Kuřecí prsa", "🍗"), ("Kuře", "🍗"), ("Mleté maso", "🥩"), ("Vepřové", "🥩"), ("Hovězí", "🥩"),
                     ("Losos", "🐟"), ("Ryba", "🐟"), ("Krevety", "🦐"), ("Slanina", "🥓"), ("Párky", "🌭"), ("Klobása", "🌭")]),
            (.deli, [("Šunka", "🥓"), ("Salám", "🍖"), ("Sýr", "🧀"), ("Eidam", "🧀"), ("Mozzarella", "🧀"),
                     ("Parmazán", "🧀"), ("Lučina", "🧀"), ("Pomazánka", "🥣")]),
            (.frozen, [("Zmrzlina", "🍨"), ("Mražená zelenina", "🧊"), ("Pizza", "🍕"), ("Hranolky", "🍟"), ("Led", "🧊")]),
            (.pantry, [("Těstoviny", "🍝"), ("Rýže", "🍚"), ("Mouka", "🌾"), ("Cukr", "🍬"), ("Sůl", "🧂"), ("Olej", "🫒"),
                       ("Olivový olej", "🫒"), ("Ocet", "🫙"), ("Kečup", "🥫"), ("Hořčice", "🫙"), ("Majonéza", "🫙"),
                       ("Konzerva", "🥫"), ("Tuňák", "🥫"), ("Fazole", "🫘"), ("Čočka", "🫘"), ("Ovesné vločky", "🥣"),
                       ("Müsli", "🥣"), ("Med", "🍯"), ("Džem", "🍓"), ("Káva", "☕️"), ("Čaj", "🍵"), ("Koření", "🧂"),
                       ("Droždí", "🍞"), ("Prášek do pečiva", "🧁"), ("Arašídové máslo", "🥜")]),
            (.sweets, [("Čokoláda", "🍫"), ("Sušenky", "🍪"), ("Chipsy", "🥔"), ("Bonbony", "🍬"), ("Oříšky", "🥜"),
                       ("Popcorn", "🍿"), ("Tyčinky", "🥨")]),
            (.drinks, [("Voda", "💧"), ("Minerálka", "💧"), ("Džus", "🧃"), ("Limonáda", "🥤"), ("Pivo", "🍺"),
                       ("Víno", "🍷"), ("Sirup", "🧃"), ("Kola", "🥤"), ("Prosecco", "🥂")]),
            (.drugstore, [("Toaletní papír", "🧻"), ("Zubní pasta", "🪥"), ("Kartáček", "🪥"), ("Šampon", "🧴"),
                          ("Sprchový gel", "🧴"), ("Mýdlo", "🧼"), ("Deodorant", "🧴"), ("Plenky", "👶"),
                          ("Vlhčené ubrousky", "🧻"), ("Krém", "🧴"), ("Vatové tamponky", "⚪️"), ("Náplasti", "🩹")]),
            (.household, [("Prášek na praní", "🧺"), ("Aviváž", "🧺"), ("Jar", "🧽"), ("Houbičky", "🧽"),
                          ("Tablety do myčky", "🫧"), ("Pytle na odpadky", "🗑️"), ("Papírové utěrky", "🧻"),
                          ("Alobal", "🪙"), ("Čisticí prostředek", "🧴"), ("Baterie", "🔋"), ("Žárovka", "💡"),
                          ("Svíčky", "🕯️")]),
            (.other, [("Krmivo pro kočku", "🐈"), ("Krmivo pro psa", "🐕"), ("Květiny", "💐"), ("Dárek", "🎁")]),
        ]
        return raw.flatMap { category, items in items.map { Entry(name: $0.0, emoji: $0.1, category: category) } }
    }()

    /// Icon and aisle for a name: an exact catalogue match, then a stem match, else 🛒 Ostatní.
    public static func guess(_ name: String) -> (emoji: String, category: GroceryCategory) {
        if let entry = match(name) { return (entry.emoji, entry.category) }
        return ("🛒", .other)
    }

    public static func match(_ name: String) -> Entry? {
        let key = ShoppingItem.key(name)
        guard !key.isEmpty else { return nil }
        if let exact = entries.first(where: { ShoppingItem.key($0.name) == key }) { return exact }
        // Stems: the first 4+ letters of each word ("rohlik" ↔ "rohliky", "kureci" ↔ "kureci prsa").
        let stem = String(key.prefix(max(4, key.count - 2)))
        return entries.first { entry in
            let entryKey = ShoppingItem.key(entry.name)
            return entryKey.hasPrefix(stem) || (key.count >= 4 && key.hasPrefix(String(entryKey.prefix(max(4, entryKey.count - 2)))))
        }
    }

    /// Names to offer while typing: what the household bought before first, then the catalogue.
    public static func suggestions(for text: String, known: [ShoppingItem], limit: Int = 8) -> [Entry] {
        let key = ShoppingItem.key(text)
        guard !key.isEmpty else { return [] }
        var seen = Set<String>()
        var result: [Entry] = []
        let mine = known.sorted { $0.timesBought > $1.timesBought }
            .map { Entry(name: $0.name, emoji: $0.emoji, category: $0.category) }
        for entry in mine + entries {
            let k = ShoppingItem.key(entry.name)
            guard k.contains(key), seen.insert(k).inserted else { continue }
            result.append(entry)
            if result.count == limit { break }
        }
        return result
    }
}
