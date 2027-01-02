import Foundation

/// Aisles of the shared shopping list, in the order you walk through a Czech supermarket.
public enum GroceryCategory: String, Codable, CaseIterable, Sendable, Identifiable {
    case produce, bakery, dairy, meat, deli, frozen, pantry, spices, sweets, drinks, drugstore, household, other

    public var id: String { rawValue }

    public var czech: String {
        switch self {
        case .produce: "Ovoce a zelenina"
        case .bakery: "Chléb a pečivo"
        case .dairy: "Mléčné a vejce"
        case .meat: "Maso a ryby"
        case .deli: "Uzeniny a sýry"
        case .frozen: "Mražené"
        case .pantry: "Trvanlivé"
        case .spices: "Koření a dochucovadla"
        case .sweets: "Sladké a slané"
        case .drinks: "Nápoje"
        case .drugstore: "Drogerie"
        case .household: "Domácnost"
        case .other: "Ostatní"
        }
    }

    public var emoji: String {
        switch self {
        case .produce: "🥦"
        case .bakery: "🥖"
        case .dairy: "🥛"
        case .meat: "🥩"
        case .deli: "🧀"
        case .frozen: "🧊"
        case .pantry: "🥫"
        case .spices: "🧂"
        case .sweets: "🍫"
        case .drinks: "🧃"
        case .drugstore: "🧴"
        case .household: "🧽"
        case .other: "🛒"
        }
    }

    /// The aisle written in `category` for apps older than 0.26.12, which don't know newer aisles.
    public var storedForOlderApps: GroceryCategory { self == .spices ? .pantry : self }

    public var colorHex: String {
        switch self {
        case .produce: "#7BC67E"
        case .bakery: "#E0A458"
        case .dairy: "#8FC1E3"
        case .meat: "#E57373"
        case .deli: "#F2C94C"
        case .frozen: "#6FC3DF"
        case .pantry: "#B5A48B"
        case .spices: "#D9A05B"
        case .sweets: "#C08497"
        case .drinks: "#5DA9E9"
        case .drugstore: "#A78BDA"
        case .household: "#8D99AE"
        case .other: "#9AA5B1"
        }
    }
}

/// One food or thing you buy. It stays in the household's catalogue after it's bought, so it
/// shows up under "Naposledy nakupované" and goes back on the list with one tap.
public struct ShoppingItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var emoji: String
    public var category: GroceryCategory
    /// On the list now (to buy).
    public var isOnList: Bool
    /// When it was last put on the list (newest at the end of its aisle).
    public var addedAt: Date
    public var addedBy: UUID?
    public var lastBoughtAt: Date?
    public var timesBought: Int
    /// Optional note like "2 ks" or "bez laktózy".
    public var note: String
    /// The built-in catalogue name this item replaces, when the household renamed it.
    public var catalogName: String?
    /// Bought on this trip: still shown greyed at the bottom of the list until "Vyčistit koupené".
    public var inCart: Bool?
    /// Removed from the catalogue by the household ("plenky už nepotřebujeme"): not offered anywhere
    /// until someone adds it by name again or brings it back.
    public var hiddenFromCatalog: Bool?
    /// "Až bude ve slevě": not urgent, buy it only for a good price. Cleared once it's bought.
    public var whenOnSale: Bool?

    public var isInCart: Bool { inCart == true }
    public var isHidden: Bool { hiddenFromCatalog == true }
    public var waitsForSale: Bool {
        get { whenOnSale == true }
        set { whenOnSale = newValue ? true : nil }
    }

    public init(id: UUID = UUID(), name: String, emoji: String, category: GroceryCategory, isOnList: Bool = true,
                addedAt: Date = Date(), addedBy: UUID? = nil, lastBoughtAt: Date? = nil, timesBought: Int = 0,
                note: String = "", catalogName: String? = nil) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.category = category
        self.isOnList = isOnList
        self.addedAt = addedAt
        self.addedBy = addedBy
        self.lastBoughtAt = lastBoughtAt
        self.timesBought = timesBought
        self.note = note
        self.catalogName = catalogName
    }

    public var key: String { Self.key(name) }

    // 0.26.12: the aisle "Koření a dochucovadla" is new. iPhones with an older app can't read it,
    // and a record they can't read would be deleted when they save. So `category` is stored as
    // "pantry" for spices and the real aisle goes in `aisle`, which older apps ignore.
    enum CodingKeys: String, CodingKey {
        case id, name, emoji, category, aisle, isOnList, addedAt, addedBy, lastBoughtAt, timesBought, note
        case catalogName, inCart, hiddenFromCatalog, whenOnSale
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji) ?? GroceryCatalog.unknownEmoji
        let stored = (try c.decodeIfPresent(String.self, forKey: .category)).flatMap(GroceryCategory.init(rawValue:)) ?? .other
        let aisle = (try c.decodeIfPresent(String.self, forKey: .aisle)).flatMap(GroceryCategory.init(rawValue:))
        category = aisle ?? stored
        isOnList = try c.decodeIfPresent(Bool.self, forKey: .isOnList) ?? false
        addedAt = try c.decodeIfPresent(Date.self, forKey: .addedAt) ?? Date(timeIntervalSince1970: 0)
        addedBy = try c.decodeIfPresent(UUID.self, forKey: .addedBy)
        lastBoughtAt = try c.decodeIfPresent(Date.self, forKey: .lastBoughtAt)
        timesBought = try c.decodeIfPresent(Int.self, forKey: .timesBought) ?? 0
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        catalogName = try c.decodeIfPresent(String.self, forKey: .catalogName)
        inCart = try c.decodeIfPresent(Bool.self, forKey: .inCart)
        hiddenFromCatalog = try c.decodeIfPresent(Bool.self, forKey: .hiddenFromCatalog)
        whenOnSale = try c.decodeIfPresent(Bool.self, forKey: .whenOnSale)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(emoji, forKey: .emoji)
        try c.encode(category.storedForOlderApps.rawValue, forKey: .category)
        if category != category.storedForOlderApps { try c.encode(category.rawValue, forKey: .aisle) }
        try c.encode(isOnList, forKey: .isOnList)
        try c.encode(addedAt, forKey: .addedAt)
        try c.encodeIfPresent(addedBy, forKey: .addedBy)
        try c.encodeIfPresent(lastBoughtAt, forKey: .lastBoughtAt)
        try c.encode(timesBought, forKey: .timesBought)
        try c.encode(note, forKey: .note)
        try c.encodeIfPresent(catalogName, forKey: .catalogName)
        try c.encodeIfPresent(inCart, forKey: .inCart)
        try c.encodeIfPresent(hiddenFromCatalog, forKey: .hiddenFromCatalog)
        try c.encodeIfPresent(whenOnSale, forKey: .whenOnSale)
    }

    /// Case- and accent-insensitive name, so "Rohlíky" and "rohliky" are one item.
    public static func key(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ"))
            .lowercased()
    }
}

/// The list logic, kept apart from the UI and tested.
public enum ShoppingList {
    /// 0.26.12: spices and condiments the household already has (from "Trvanlivé") move to the new
    /// aisle "Koření a dochucovadla". Only exact catalogue names; returns the ids that moved.
    @discardableResult
    public static func moveSpicesToOwnAisle(_ items: inout [ShoppingItem]) -> [UUID] {
        let spices = Set(GroceryCatalog.entries.filter { $0.category == .spices }.map { ShoppingItem.key($0.name) })
        var moved: [UUID] = []
        for i in items.indices where items[i].category == .pantry {
            let names = [items[i].name, items[i].catalogName].compactMap { $0 }.map(ShoppingItem.key)
            if names.contains(where: spices.contains) {
                items[i].category = .spices
                moved.append(items[i].id)
            }
        }
        return moved
    }

    /// Items on the list grouped by aisle (store order), each aisle in the order things were added.
    public static func aisles(_ items: [ShoppingItem]) -> [(category: GroceryCategory, items: [ShoppingItem])] {
        let onList = items.filter(\.isOnList)
        return GroceryCategory.allCases.compactMap { category in
            let inAisle = onList.filter { $0.category == category }.sorted { ($0.addedAt, $0.name) < ($1.addedAt, $1.name) }
            return inAisle.isEmpty ? nil : (category, inAisle)
        }
    }

    /// "Naposledy nakupované": not on the list, bought before; often-bought and recent first.
    public static func recent(_ items: [ShoppingItem], now: Date = Date(), limit: Int = 24) -> [ShoppingItem] {
        items.filter { !$0.isOnList && !$0.isHidden && $0.lastBoughtAt != nil }
            .sorted { score($0, now: now) > score($1, now: now) }
            .prefix(limit)
            .map { $0 }
    }

    /// Frequency matters, but something bought yesterday beats something bought ten times last year.
    static func score(_ item: ShoppingItem, now: Date) -> Double {
        let days = item.lastBoughtAt.map { max(0, now.timeIntervalSince($0) / 86_400) } ?? 365
        return Double(item.timesBought) + 4 * exp(-days / 10)
    }

    /// Adds a thing by name: an item already known (bought before) goes back on the list,
    /// a new one gets its icon and aisle from the catalogue. Returns the item's id.
    @discardableResult
    public static func add(_ name: String, to items: inout [ShoppingItem], by member: UUID?, now: Date = Date()) -> UUID? {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let key = ShoppingItem.key(clean)
        if let i = items.firstIndex(where: { $0.key == key }) {
            items[i].hiddenFromCatalog = nil
            if !items[i].isOnList {
                items[i].isOnList = true
                items[i].inCart = nil
                items[i].addedAt = now
                items[i].addedBy = member
            }
            return items[i].id
        }
        let guess = GroceryCatalog.guess(clean)
        let item = ShoppingItem(name: clean.prefix(1).uppercased() + clean.dropFirst(), emoji: guess.emoji,
                                category: guess.category, addedAt: now, addedBy: member)
        items.append(item)
        return item.id
    }

    /// Takes a thing out of the catalogue for good (and off the list). Built-in names are remembered
    /// as hidden so they don't come back; the household's own things are simply removed.
    public static func hide(name: String, emoji: String, category: GroceryCategory, in items: inout [ShoppingItem]) {
        let key = ShoppingItem.key(name)
        let builtIn = GroceryCatalog.entries.contains { ShoppingItem.key($0.name) == key }
        if let i = items.firstIndex(where: { $0.key == key || $0.catalogName.map(ShoppingItem.key) == key }) {
            let isBuiltIn = builtIn || items[i].catalogName != nil
            guard isBuiltIn else { items.remove(at: i); return }
            items[i].hiddenFromCatalog = true
            items[i].isOnList = false
            items[i].inCart = nil
        } else if builtIn {
            var item = ShoppingItem(name: name, emoji: emoji, category: category, isOnList: false)
            item.hiddenFromCatalog = true
            items.append(item)
        }
    }

    /// Hidden things, to bring back.
    public static func hidden(_ items: [ShoppingItem]) -> [ShoppingItem] {
        items.filter(\.isHidden).sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    /// Tapped on the list: bought, off the list and straight into "Naposledy nakupované"
    /// (her wish; no "Koupeno" step any more).
    public static func markBought(_ id: UUID, in items: inout [ShoppingItem], now: Date = Date()) {
        guard let i = items.firstIndex(where: { $0.id == id }), items[i].isOnList else { return }
        items[i].isOnList = false
        items[i].lastBoughtAt = now
        items[i].timesBought += 1
        items[i].inCart = nil
        items[i].whenOnSale = nil
        // The amount was for this trip only; "bez laktózy" stays for the next one.
        items[i].note = ShoppingQuantity.withoutAmount(items[i].note)
    }

    /// Not needed after all: off the list without being bought. It stays in the catalogue.
    public static func takeOff(_ id: UUID, in items: inout [ShoppingItem]) {
        guard let i = items.firstIndex(where: { $0.id == id }), items[i].isOnList else { return }
        items[i].isOnList = false
        items[i].inCart = nil
        items[i].whenOnSale = nil
        items[i].note = ShoppingQuantity.withoutAmount(items[i].note)
    }

    /// Puts an item back exactly as it was before a tap (bought, taken off or deleted by mistake).
    public static func restore(_ item: ShoppingItem, in items: inout [ShoppingItem]) {
        if let i = items.firstIndex(where: { $0.id == item.id }) { items[i] = item } else { items.append(item) }
    }

    /// Bought on this trip, newest at the bottom ("Koupeno" under the list).
    public static func cart(_ items: [ShoppingItem]) -> [ShoppingItem] {
        items.filter { $0.isInCart && !$0.isOnList }
            .sorted { ($0.lastBoughtAt ?? .distantPast) < ($1.lastBoughtAt ?? .distantPast) }
    }

    /// Tapped by mistake: back on the list, as if it was never bought.
    public static func unmarkBought(_ id: UUID, in items: inout [ShoppingItem]) {
        guard let i = items.firstIndex(where: { $0.id == id }), items[i].isInCart else { return }
        items[i].isOnList = true
        items[i].inCart = nil
        items[i].timesBought = max(0, items[i].timesBought - 1)
    }

    /// "Vyčistit koupené": the bought things leave the list (they stay in "Naposledy nakupované").
    public static func clearCart(_ items: inout [ShoppingItem]) {
        for i in items.indices where items[i].isInCart { items[i].inCart = nil }
    }

    /// Tapped under "Naposledy nakupované": back on the list.
    public static func putBack(_ id: UUID, in items: inout [ShoppingItem], by member: UUID?, now: Date = Date()) {
        guard let i = items.firstIndex(where: { $0.id == id }), !items[i].isOnList else { return }
        items[i].isOnList = true
        items[i].inCart = nil
        items[i].addedAt = now
        items[i].addedBy = member
    }
}

extension ShoppingList {
    /// The list as plain text to send to someone (Zprávy, WhatsApp…), by aisle.
    public static func text(_ items: [ShoppingItem]) -> String {
        let aisles = aisles(items)
        guard !aisles.isEmpty else { return "🛒 Nákupní seznam je prázdný." }
        var lines = ["🛒 Nákupní seznam"]
        for aisle in aisles {
            lines.append("")
            lines.append("\(aisle.category.emoji) \(aisle.category.czech)")
            for item in aisle.items {
                let details = [item.note, item.waitsForSale ? "až bude ve slevě" : ""].filter { !$0.isEmpty }
                lines.append("☐ \(item.emoji) \(item.name)" + (details.isEmpty ? "" : " (\(details.joined(separator: ", ")))"))
            }
        }
        return lines.joined(separator: "\n")
    }

    /// How many things are on the list in each aisle (for the widget).
    public static func counts(_ items: [ShoppingItem]) -> [(category: GroceryCategory, count: Int)] {
        aisles(items).map { ($0.category, $0.items.count) }
    }
}

extension ShoppingList {
    /// "mléko, 2 ks" → ("mléko", "2 ks"): the text after the first comma is the note.
    public static func splitNote(_ text: String) -> (name: String, note: String) {
        guard let comma = text.firstIndex(of: ",") else {
            return (text.trimmingCharacters(in: .whitespaces), "")
        }
        return (String(text[..<comma]).trimmingCharacters(in: .whitespaces),
                String(text[text.index(after: comma)...]).trimmingCharacters(in: .whitespaces))
    }

    /// Spoken list → things to buy: "chci koupit tuňáka, rýži a 2 mléka"
    /// → [("Tuňák", ""), ("Rýže", ""), ("Mléko", "2 ks")].
    /// Lead-in words are dropped, numbers become a note, and spoken forms ("tuňáka", "mléka")
    /// are turned back into the household's own item or the catalogue name.
    public static func parseDictation(_ text: String, known: [ShoppingItem] = []) -> [(name: String, note: String)] {
        var normalized = " " + text.lowercased() + " "
        for joiner in [" a pak ", " a taky ", " a ještě ", " a také ", " pak ", " potom ", " taky ", " také ",
                       " ještě ", " a ", " i ", " plus ", " nebo "] {
            normalized = normalized.replacingOccurrences(of: joiner, with: " , ")
        }
        for mark in [".", ";", "!", "?", ":"] { normalized = normalized.replacingOccurrences(of: mark, with: ",") }
        let numbers: [String: Int] = ["jeden": 1, "jedna": 1, "jedno": 1, "jednu": 1, "dva": 2, "dvě": 2, "tři": 3,
                                      "čtyři": 4, "pět": 5, "šest": 6, "sedm": 7, "osm": 8, "devět": 9, "deset": 10,
                                      "jedenáct": 11, "dvanáct": 12, "patnáct": 15, "dvacet": 20, "dvoje": 2, "troje": 3,
                                      "pár": 2]
        // Words that only lead in to the list ("chci koupit", "potřebuju ještě", "kup prosím").
        let fillers: Set<String> = ["a", "pak", "potom", "taky", "také", "ještě", "plus", "i", "chci", "chtěla", "chtěl",
                                    "bych", "bychom", "chceme", "koupit", "nakoupit", "kup", "kupte", "koupíme", "koupím",
                                    "potřebuju", "potřebuji", "potřebujeme", "musím", "musíme", "prosím", "přidej",
                                    "přidat", "napiš", "zapiš", "do", "seznamu", "nákupu", "nákupního", "mi", "nám",
                                    "tam", "si", "nějaké", "nějaký", "nějakou", "něco", "jo", "no", "tak", "taky,"]
        let units: [String: String] = ["kila": "kg", "kilo": "kg", "kil": "kg", "kg": "kg", "litry": "l", "litr": "l",
                                       "litrů": "l", "l": "l", "balení": "balení", "kusy": "ks", "kusů": "ks", "kus": "ks",
                                       "ks": "ks", "gramů": "g", "g": "g", "deka": "dkg", "dkg": "dkg",
                                       "plechovky": "plechovky", "plechovek": "plechovek"]
        var result: [(String, String)] = []
        for part in normalized.split(separator: ",") {
            var words = part.split(separator: " ").map(String.init)
            while let first = words.first, fillers.contains(first) { words.removeFirst() }
            guard !words.isEmpty else { continue }
            var note = ""
            if let n = Int(words[0]) ?? numbers[words[0]], words.count > 1 {
                note = "\(n) ks"
                words.removeFirst()
                // "2 kila mouky", "3 litry mléka": keep the unit in the note.
                if words.count > 1, let unit = units[words[0]] {
                    note = "\(n) \(unit)"
                    words.removeFirst()
                }
            }
            let spoken = words.joined(separator: " ").trimmingCharacters(in: .whitespaces)
            guard !spoken.isEmpty else { continue }
            if words.count >= 2, GroceryCatalog.exactOrStem(spoken, known: known) == nil,
               let pieces = segment(words, firstNote: note, known: known, numbers: numbers, units: units, fillers: fillers) {
                // "tuňáka rýži dvě mléka" said in one breath, without "a" or pauses: separate things.
                result += pieces
                continue
            }
            let name = GroceryCatalog.baseName(spoken, known: known)
                ?? spoken.prefix(1).uppercased() + spoken.dropFirst()
            result.append((name, note))
        }
        return result
    }

    /// Splits words said in one breath into things: known names (up to 3 words, catalogue or the
    /// household's own) become separate items, a number belongs to the thing after it, words
    /// starting with "bez", "na", "s"… after a thing go to its note ("mléko bez laktózy"), and other
    /// unknown words stay together as one thing. Nil when nothing in it is known (then the whole
    /// phrase is one thing, e.g. "modrý papír na dárky").
    static func segment(_ words: [String], firstNote: String, known: [ShoppingItem], numbers: [String: Int],
                        units: [String: String], fillers: Set<String>) -> [(String, String)]? {
        let connectors: Set<String> = ["bez", "na", "s", "se", "z", "ze", "do", "pro", "k", "ke", "od", "v", "ve", "na"]
        var result: [(String, String)] = []
        var unknown: [String] = []
        var pendingNote = firstNote
        var anyKnown = false
        var i = 0

        func capitalized(_ text: String) -> String { text.prefix(1).uppercased() + text.dropFirst() }
        func flushUnknown() {
            guard !unknown.isEmpty else { return }
            let text = unknown.joined(separator: " ")
            unknown = []
            // "bez laktózy" right after a thing: a detail for it, not a thing of its own.
            if let first = text.split(separator: " ").first, connectors.contains(String(first)), !result.isEmpty {
                let last = result.count - 1
                result[last].1 = result[last].1.isEmpty ? text : result[last].1 + ", " + text
                return
            }
            result.append((GroceryCatalog.baseName(text, known: known) ?? capitalized(text), pendingNote))
            pendingNote = ""
        }

        while i < words.count {
            let word = words[i]
            if let n = Int(word) ?? numbers[word], i + 1 < words.count {
                flushUnknown()
                pendingNote = "\(n) ks"
                if i + 2 < words.count, let unit = units[words[i + 1]] {
                    pendingNote = "\(n) \(unit)"
                    i += 1
                }
                i += 1
                continue
            }
            if unknown.isEmpty, fillers.contains(word), !connectors.contains(word) {
                i += 1
                continue
            }
            var matched = false
            for length in stride(from: min(3, words.count - i), through: 1, by: -1) {
                let piece = words[i..<(i + length)].joined(separator: " ")
                let name = GroceryCatalog.exactOrStem(piece, known: known)
                    // A misheard single word only at the start of a thing ("na dárky" must not become "Párky").
                    ?? (length == 1 && piece.count >= 4 && unknown.isEmpty ? GroceryCatalog.baseName(piece, known: known) : nil)
                if var name {
                    // "dobrý čaj", "červená paprika": adjectives belong to the thing after them.
                    let adjectiveEndings = ["ý", "á", "é", "í", "ou"]
                    if !unknown.isEmpty, unknown.count <= 2,
                       unknown.allSatisfy({ w in adjectiveEndings.contains { w.hasSuffix($0) } && w.count >= 4 }) {
                        name = capitalized(unknown.joined(separator: " ") + " " + name.lowercased())
                        unknown = []
                    }
                    flushUnknown()
                    result.append((name, pendingNote))
                    pendingNote = ""
                    anyKnown = true
                    i += length
                    matched = true
                    break
                }
            }
            if !matched {
                unknown.append(word)
                i += 1
            }
        }
        flushUnknown()
        return anyKnown && result.count >= 2 ? result : nil
    }

    /// Adds an imported thing: when it is already on the list, the amounts are added up
    /// ("200 g" on the list + "300 g" from a recipe → "500 g"); otherwise like `add`.
    @discardableResult
    public static func addSumming(_ name: String, note: String, to items: inout [ShoppingItem], by member: UUID?,
                                  now: Date = Date()) -> UUID? {
        let key = ShoppingItem.key(name)
        if let i = items.firstIndex(where: { $0.key == key && $0.isOnList }) {
            items[i].note = ShoppingQuantity.sum(items[i].note, note)
            return items[i].id
        }
        return add(name, note: note, to: &items, by: member, now: now)
    }

    /// Adds a thing with an optional note (overwrites the note when given).
    @discardableResult
    public static func add(_ name: String, note: String, to items: inout [ShoppingItem], by member: UUID?,
                           now: Date = Date()) -> UUID? {
        guard let id = add(name, to: &items, by: member, now: now) else { return nil }
        if !note.isEmpty, let i = items.firstIndex(where: { $0.id == id }) { items[i].note = note }
        return id
    }
}
