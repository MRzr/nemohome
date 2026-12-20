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
                        ("Citrony", "🍋"), ("Limetky", "🍋"), ("Grep", "🍊"), ("Hroznové víno", "🍇"), ("Jahody", "🍓"),
                        ("Maliny", "🫐"), ("Borůvky", "🫐"), ("Třešně", "🍒"), ("Švestky", "🫐"), ("Meruňky", "🍑"),
                        ("Broskve", "🍑"), ("Nektarinky", "🍑"), ("Meloun", "🍉"), ("Ananas", "🍍"), ("Mango", "🥭"),
                        ("Kiwi", "🥝"), ("Avokádo", "🥑"), ("Granátové jablko", "🍎"), ("Kokos", "🥥"), ("Datle", "🌴"),
                        ("Rajčata", "🍅"), ("Cherry rajčata", "🍅"), ("Okurka", "🥒"), ("Paprika", "🫑"),
                        ("Chilli papričky", "🌶️"), ("Mrkev", "🥕"), ("Petržel", "🥕"), ("Celer", "🥬"), ("Ředkvičky", "🌱"),
                        ("Červená řepa", "🫜"), ("Brambory", "🥔"), ("Batáty", "🍠"), ("Cibule", "🧅"), ("Červená cibule", "🧅"),
                        ("Jarní cibulka", "🧅"), ("Pórek", "🥬"), ("Česnek", "🧄"), ("Salát", "🥬"), ("Ledový salát", "🥬"),
                        ("Rukola", "🥬"), ("Polníček", "🥬"), ("Špenát", "🥬"), ("Zelí", "🥬"), ("Kapusta", "🥬"),
                        ("Brokolice", "🥦"), ("Květák", "🥦"), ("Kedlubna", "🥬"), ("Cuketa", "🥒"), ("Lilek", "🍆"),
                        ("Dýně", "🎃"), ("Žampiony", "🍄"), ("Kukuřice", "🌽"), ("Hrášek", "🫛"), ("Zelené fazolky", "🫛"),
                        ("Zázvor", "🫚"), ("Bylinky", "🌿"), ("Petrželka", "🌿"), ("Pažitka", "🌿"), ("Bazalka", "🌿"),
                        ("Kopr", "🌿"), ("Máta", "🌿"), ("Klíčky", "🌱")]),
            (.bakery, [("Chléb", "🍞"), ("Celozrnný chléb", "🍞"), ("Rohlíky", "🥖"), ("Celozrnné rohlíky", "🥖"),
                       ("Housky", "🥯"), ("Kaiserky", "🥯"), ("Bageta", "🥖"), ("Croissant", "🥐"), ("Toustový chléb", "🍞"),
                       ("Vánočka", "🍞"), ("Koláče", "🥮"), ("Buchty", "🥮"), ("Donut", "🍩"), ("Muffiny", "🧁"),
                       ("Loupáky", "🥐"), ("Pita", "🫓"), ("Tortilly", "🫓"), ("Knäckebrot", "🍘"), ("Strouhanka", "🍞"),
                       ("Piškoty", "🍪"), ("Bábovka", "🍰"), ("Dort", "🎂")]),
            (.dairy, [("Mléko", "🥛"), ("Trvanlivé mléko", "🥛"), ("Bezlaktózové mléko", "🥛"), ("Ovesné mléko", "🥛"),
                      ("Sójové mléko", "🥛"), ("Vejce", "🥚"), ("Máslo", "🧈"), ("Rostlinné máslo", "🧈"), ("Jogurt", "🥛"),
                      ("Bílý jogurt", "🥛"), ("Řecký jogurt", "🥛"), ("Ovocný jogurt", "🍓"), ("Skyr", "🥛"), ("Tvaroh", "🥣"),
                      ("Cottage", "🥣"), ("Smetana na vaření", "🥛"), ("Šlehačka", "🍦"), ("Zakysaná smetana", "🥛"),
                      ("Kefír", "🥛"), ("Podmáslí", "🥛"), ("Acidofilní mléko", "🥛"), ("Pudink", "🍮"), ("Mascarpone", "🥣"),
                      ("Ricotta", "🥣"), ("Žervé", "🥣")]),
            (.meat, [("Kuřecí prsa", "🍗"), ("Kuřecí stehna", "🍗"), ("Kuřecí křídla", "🍗"), ("Kuře", "🍗"), ("Krůtí maso", "🍗"),
                     ("Mleté maso", "🥩"), ("Vepřová krkovice", "🥩"), ("Vepřová panenka", "🥩"), ("Vepřové", "🥩"),
                     ("Hovězí", "🥩"), ("Hovězí steak", "🥩"), ("Telecí", "🥩"), ("Jehněčí", "🥩"), ("Králík", "🐇"),
                     ("Kachna", "🦆"), ("Žebra", "🍖"), ("Játra", "🥩"), ("Losos", "🐟"), ("Treska", "🐟"), ("Pstruh", "🐟"),
                     ("Kapr", "🐟"), ("Ryba", "🐟"), ("Rybí prsty", "🐟"), ("Krevety", "🦐"), ("Slanina", "🥓"),
                     ("Párky", "🌭"), ("Klobása", "🌭"), ("Špekáčky", "🌭"), ("Tofu", "🧊"), ("Tempeh", "🫘")]),
            (.deli, [("Šunka", "🥓"), ("Kuřecí šunka", "🥓"), ("Salám", "🍖"), ("Vysočina", "🍖"), ("Prosciutto", "🥓"),
                     ("Paštika", "🥫"), ("Sýr", "🧀"), ("Eidam", "🧀"), ("Gouda", "🧀"), ("Ementál", "🧀"), ("Čedar", "🧀"),
                     ("Mozzarella", "🧀"), ("Parmazán", "🧀"), ("Hermelín", "🧀"), ("Niva", "🧀"), ("Balkánský sýr", "🧀"),
                     ("Feta", "🧀"), ("Halloumi", "🧀"), ("Tavený sýr", "🧀"), ("Lučina", "🧀"), ("Pomazánka", "🥣"),
                     ("Hummus", "🥣"), ("Olivy", "🫒"), ("Nakládané okurky", "🥒"), ("Vlašský salát", "🥗"),
                     ("Bramborový salát", "🥗")]),
            (.frozen, [("Zmrzlina", "🍨"), ("Nanuky", "🍦"), ("Mražená zelenina", "🧊"), ("Mražený hrášek", "🫛"),
                       ("Mražené ovoce", "🍓"), ("Mražená pizza", "🍕"), ("Hranolky", "🍟"), ("Bramboráčky", "🥔"),
                       ("Pirohy", "🥟"), ("Knedlíky", "🥟"), ("Mražená ryba", "🐟"), ("Listové těsto", "🥐"), ("Led", "🧊")]),
            (.pantry, [("Těstoviny", "🍝"), ("Špagety", "🍝"), ("Lasagne", "🍝"), ("Nudle", "🍜"), ("Rýže", "🍚"),
                       ("Basmati rýže", "🍚"), ("Kuskus", "🍚"), ("Bulgur", "🍚"), ("Quinoa", "🍚"), ("Pohanka", "🌾"),
                       ("Jáhly", "🌾"), ("Mouka", "🌾"), ("Hladká mouka", "🌾"), ("Polohrubá mouka", "🌾"),
                       ("Hrubá mouka", "🌾"), ("Krupice", "🌾"), ("Cukr", "🍬"), ("Moučkový cukr", "🍬"),
                       ("Vanilkový cukr", "🍬"), ("Sůl", "🧂"), ("Pepř", "🧂"), ("Paprika mletá", "🌶️"), ("Kmín", "🧂"),
                       ("Oregano", "🌿"), ("Bobkový list", "🍃"), ("Skořice", "🧂"), ("Koření", "🧂"), ("Bujón", "🥣"),
                       ("Olej", "🫒"), ("Olivový olej", "🫒"), ("Ocet", "🫙"), ("Sójová omáčka", "🫙"), ("Kečup", "🥫"),
                       ("Hořčice", "🫙"), ("Majonéza", "🫙"), ("Tatarka", "🫙"), ("Pesto", "🫙"), ("Rajčatový protlak", "🥫"),
                       ("Passata", "🥫"), ("Loupaná rajčata", "🥫"), ("Konzerva", "🥫"), ("Tuňák", "🥫"), ("Sardinky", "🥫"),
                       ("Kukuřice v plechovce", "🌽"), ("Fazole", "🫘"), ("Cizrna", "🫘"), ("Čočka", "🫘"),
                       ("Ovesné vločky", "🥣"), ("Müsli", "🥣"), ("Cornflakes", "🥣"), ("Med", "🍯"), ("Džem", "🍓"),
                       ("Nutella", "🍫"), ("Arašídové máslo", "🥜"), ("Káva", "☕️"), ("Zrnková káva", "☕️"),
                       ("Kapsle do kávovaru", "☕️"), ("Čaj", "🍵"), ("Kakao", "🍫"), ("Droždí", "🍞"),
                       ("Prášek do pečiva", "🧁"), ("Jedlá soda", "🧁"), ("Želatina", "🍮"), ("Kokosové mléko", "🥥"),
                       ("Strouhaný kokos", "🥥"), ("Rozinky", "🍇"), ("Mandle", "🥜"), ("Vlašské ořechy", "🥜"),
                       ("Lněné semínko", "🌾"), ("Chia semínka", "🌾"), ("Instantní polévka", "🍜")]),
            (.sweets, [("Čokoláda", "🍫"), ("Hořká čokoláda", "🍫"), ("Sušenky", "🍪"), ("Oplatky", "🧇"),
                       ("Perník", "🍪"), ("Chipsy", "🥔"), ("Bonbony", "🍬"), ("Gumoví medvídci", "🧸"), ("Lízátka", "🍭"),
                       ("Oříšky", "🥜"), ("Arašídy", "🥜"), ("Kešu", "🥜"), ("Pistácie", "🥜"), ("Popcorn", "🍿"),
                       ("Tyčinky", "🥨"), ("Krekry", "🍘"), ("Rýžové chlebíčky", "🍘"), ("Müsli tyčinky", "🍫"),
                       ("Sušené ovoce", "🍑"), ("Žvýkačky", "🫧")]),
            (.drinks, [("Voda", "💧"), ("Neperlivá voda", "💧"), ("Perlivá voda", "💧"), ("Minerálka", "💧"),
                       ("Džus", "🧃"), ("Pomerančový džus", "🍊"), ("Jablečný džus", "🍎"), ("Smoothie", "🥤"),
                       ("Limonáda", "🥤"), ("Kola", "🥤"), ("Ledový čaj", "🧋"), ("Sirup", "🧃"), ("Energetický nápoj", "⚡️"),
                       ("Pivo", "🍺"), ("Nealko pivo", "🍺"), ("Víno", "🍷"), ("Červené víno", "🍷"), ("Bílé víno", "🥂"),
                       ("Prosecco", "🥂"), ("Rum", "🥃"), ("Gin", "🍸"), ("Tonik", "🥤")]),
            (.drugstore, [("Toaletní papír", "🧻"), ("Kapesníky", "🤧"), ("Zubní pasta", "🪥"), ("Kartáček", "🪥"),
                          ("Zubní nit", "🪥"), ("Ústní voda", "🧴"), ("Šampon", "🧴"), ("Kondicionér", "🧴"),
                          ("Sprchový gel", "🧴"), ("Mýdlo", "🧼"), ("Tekuté mýdlo", "🧼"), ("Deodorant", "🧴"),
                          ("Krém", "🧴"), ("Tělové mléko", "🧴"), ("Opalovací krém", "🧴"), ("Žiletky", "🪒"),
                          ("Pěna na holení", "🧴"), ("Odličovací tampony", "⚪️"), ("Vatové tyčinky", "⚪️"),
                          ("Vložky", "🌸"), ("Tampony", "🌸"), ("Plenky", "👶"), ("Vlhčené ubrousky", "🧻"),
                          ("Náplasti", "🩹"), ("Vitamíny", "💊"), ("Léky", "💊"), ("Gumičky do vlasů", "🎀")]),
            (.household, [("Prášek na praní", "🧺"), ("Gel na praní", "🧺"), ("Aviváž", "🧺"), ("Odstraňovač skvrn", "🧺"),
                          ("Jar", "🧽"), ("Houbičky", "🧽"), ("Hadříky", "🧽"), ("Tablety do myčky", "🫧"),
                          ("Sůl do myčky", "🧂"), ("Leštidlo do myčky", "🫧"), ("Čistič na WC", "🚽"),
                          ("Čistič na okna", "🪟"), ("Čisticí prostředek", "🧴"), ("Savo", "🧴"), ("Odvápňovač", "🧴"),
                          ("Pytle na odpadky", "🗑️"), ("Papírové utěrky", "🧻"), ("Ubrousky", "🧻"), ("Alobal", "🪙"),
                          ("Potravinová fólie", "🎞️"), ("Pečicí papír", "📜"), ("Sáčky na svačinu", "🛍️"),
                          ("Zip sáčky", "🛍️"), ("Baterie", "🔋"), ("Žárovka", "💡"), ("Svíčky", "🕯️"),
                          ("Zápalky", "🔥"), ("Osvěžovač vzduchu", "🌸")]),
            (.other, [("Krmivo pro kočku", "🐈"), ("Kočkolit", "🐈"), ("Krmivo pro psa", "🐕"), ("Pamlsky pro psa", "🦴"),
                      ("Květiny", "💐"), ("Hlína", "🪴"), ("Dárek", "🎁"), ("Přání", "💌"), ("Dárková taška", "🛍️"),
                      ("Noviny", "📰")]),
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

    /// The dictionary form of a spoken name: "tuňáka" → "Tuňák", "rýži" → "Rýže", "hladkou mouku"
    /// → "Hladká mouka". Looks at the household's own items first, then the catalogue, comparing
    /// word stems with Czech case endings cut off. nil when nothing fits.
    public static func baseName(_ spoken: String, known: [ShoppingItem] = []) -> String? {
        let key = ShoppingItem.key(spoken)
        guard !key.isEmpty else { return nil }
        let names = known.map(\.name) + entries.map(\.name)
        if let exact = names.first(where: { ShoppingItem.key($0) == key }) { return exact }
        let spokenStems = stems(key)
        if let byStem = names.first(where: { stems(ShoppingItem.key($0)) == spokenStems }) { return byStem }
        // Misheard by a letter or two ("rohlýky", "jogurd", "banány" → "bonány"): the closest name
        // with the same number of words, if it is close enough for the word's length.
        let joined = spokenStems.joined(separator: " ")
        let allowed = joined.count >= 8 ? 2 : joined.count >= 4 ? 1 : 0
        guard allowed > 0 else { return nil }
        var best: (name: String, distance: Int)?
        for name in names {
            let candidate = stems(ShoppingItem.key(name))
            guard candidate.count == spokenStems.count else { continue }
            let d = editDistance(joined, candidate.joined(separator: " "))
            if d <= allowed, d < (best?.distance ?? .max) { best = (name, d) }
        }
        return best?.name
    }

    /// Levenshtein distance with adjacent swaps counted as one edit.
    static func editDistance(_ a: String, _ b: String) -> Int {
        let x = Array(a), y = Array(b)
        if x.isEmpty { return y.count }
        if y.isEmpty { return x.count }
        var d = Array(repeating: Array(repeating: 0, count: y.count + 1), count: x.count + 1)
        for i in 0...x.count { d[i][0] = i }
        for j in 0...y.count { d[0][j] = j }
        for i in 1...x.count {
            for j in 1...y.count {
                let cost = x[i - 1] == y[j - 1] ? 0 : 1
                d[i][j] = min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost)
                if i > 1, j > 1, x[i - 1] == y[j - 2], x[i - 2] == y[j - 1] {
                    d[i][j] = min(d[i][j], d[i - 2][j - 2] + 1)
                }
            }
        }
        return d[x.count][y.count]
    }

    /// Words said without "a" or a pause ("mléko chleba vajíčka"): split into known things when
    /// every piece is one; nil when the words don't split cleanly (then they stay one item).
    public static func split(_ spoken: String, known: [ShoppingItem] = []) -> [String]? {
        let words = spoken.split(separator: " ").map(String.init)
        guard words.count >= 2 else { return nil }
        var result: [String] = []
        var i = 0
        while i < words.count {
            var matched = false
            // Longest piece first, so "hladká mouka" wins over "mouka".
            for length in stride(from: min(3, words.count - i), through: 1, by: -1) {
                let piece = words[i..<(i + length)].joined(separator: " ")
                if let name = exactOrStem(piece, known: known) {
                    result.append(name)
                    i += length
                    matched = true
                    break
                }
            }
            if !matched { return nil }
        }
        return result.count >= 2 ? result : nil
    }

    /// Like `baseName` without the fuzzy step (safer when splitting).
    static func exactOrStem(_ spoken: String, known: [ShoppingItem]) -> String? {
        let key = ShoppingItem.key(spoken)
        guard !key.isEmpty else { return nil }
        let names = known.map(\.name) + entries.map(\.name)
        if let exact = names.first(where: { ShoppingItem.key($0) == key }) { return exact }
        let spokenStems = stems(key)
        return names.first { stems(ShoppingItem.key($0)) == spokenStems }
    }

    /// Each word without its case ending ("mleka" → "mlek", "ryzi" → "ryz"); short words stay whole.
    static func stems(_ key: String) -> [String] {
        let endings = ["ami", "ech", "ich", "ovi", "um", "ou", "em", "a", "u", "y", "e", "i", "o"]
        return key.split(separator: " ").map { word in
            let w = String(word)
            for ending in endings where w.hasSuffix(ending) && w.count - ending.count >= 3 {
                return String(w.dropLast(ending.count))
            }
            return w
        }
    }

    /// Names to offer while typing: what the household bought before first, then the catalogue.
    public static func suggestions(for text: String, known: [ShoppingItem], limit: Int = 8) -> [Entry] {
        let key = ShoppingItem.key(text)
        guard !key.isEmpty else { return [] }
        var seen = Set<String>()
        var result: [Entry] = []
        let hidden = Set(known.filter(\.isHidden).flatMap { [$0.key] + ($0.catalogName.map { [ShoppingItem.key($0)] } ?? []) })
        let mine = known.filter { !$0.isHidden }.sorted { $0.timesBought > $1.timesBought }
            .map { Entry(name: $0.name, emoji: $0.emoji, category: $0.category) }
        for entry in mine + entries {
            let k = ShoppingItem.key(entry.name)
            guard k.contains(key), !hidden.contains(k), seen.insert(k).inserted else { continue }
            result.append(entry)
            if result.count == limit { break }
        }
        return result
    }

    /// What one aisle of the catalogue shows: the household's own things in it (custom ones, or
    /// built-in ones moved here), then the built-in ones, with the icon the household gave them.
    public static func aisle(_ category: GroceryCategory, known: [ShoppingItem]) -> [Entry] {
        var builtInAisle: [String: GroceryCategory] = [:]
        for entry in entries { builtInAisle[ShoppingItem.key(entry.name)] = entry.category }
        var knownByKey: [String: ShoppingItem] = [:]
        for item in known { knownByKey[item.key] = item }
        // A renamed built-in is found under its original catalogue name too.
        for item in known { if let original = item.catalogName { knownByKey[ShoppingItem.key(original)] = item } }
        let own = known.filter { item in
            guard item.category == category, !item.isHidden else { return false }
            if let original = item.catalogName, builtInAisle[ShoppingItem.key(original)] == category { return false }
            return builtInAisle[item.key] != category
        }
            .sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
            .map { Entry(name: $0.name, emoji: $0.emoji, category: category) }
        let builtIn: [Entry] = entries.compactMap { entry in
            guard entry.category == category else { return nil }
            guard let mine = knownByKey[ShoppingItem.key(entry.name)] else { return entry }
            if mine.isHidden { return nil }
            return mine.category == category ? Entry(name: mine.name, emoji: mine.emoji, category: category) : nil
        }
        return own + builtIn
    }
}
