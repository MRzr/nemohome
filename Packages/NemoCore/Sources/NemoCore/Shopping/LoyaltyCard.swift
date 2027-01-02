import Foundation

/// A store loyalty card kept with the shopping list: a photo of the card and, when the iPhone
/// could read it, its barcode, so it can be shown big at the till. Shared with the household
/// unless whoever added it keeps it to themselves.
public struct LoyaltyCard: Identifiable, Codable, Hashable, Sendable {
    /// Barcode kinds the app can draw again at the till.
    public enum Symbology: String, Codable, CaseIterable, Sendable {
        case ean13, ean8, code128, qr, pdf417, aztec
        /// Read from the photo but can't be redrawn: the photo is shown instead.
        case other
    }

    /// Filter chips above the tiles.
    public enum Category: String, Codable, CaseIterable, Sendable {
        case supermarket, drugstore, pharmacy, home, fashion, other
        public var czech: String {
            switch self {
            case .supermarket: return "Supermarkety"
            case .drugstore: return "Drogerie"
            case .pharmacy: return "Lékárny"
            case .home: return "Dům a nábytek"
            case .fashion: return "Móda a kosmetika"
            case .other: return "Ostatní"
            }
        }
        public var symbol: String {
            switch self {
            case .supermarket: return "cart.fill"
            case .drugstore: return "sparkles"
            case .pharmacy: return "pills.fill"
            case .home: return "sofa.fill"
            case .fashion: return "tshirt.fill"
            case .other: return "tag.fill"
            }
        }
    }

    /// A shop's branch: near it the phone offers this card.
    public struct Place: Codable, Hashable, Sendable, Identifiable {
        public var name: String
        public var latitude: Double
        public var longitude: Double
        public var id: String { String(format: "%.5f,%.5f", latitude, longitude) }

        public init(name: String, latitude: Double, longitude: Double) {
            self.name = name
            self.latitude = latitude
            self.longitude = longitude
        }

        /// Metres to another point (haversine, good enough for "which shop is nearest").
        public func distance(toLatitude lat: Double, longitude lon: Double) -> Double {
            let r = 6_371_000.0
            let dLat = (lat - latitude) * .pi / 180, dLon = (lon - longitude) * .pi / 180
            let a = sin(dLat / 2) * sin(dLat / 2)
                + cos(latitude * .pi / 180) * cos(lat * .pi / 180) * sin(dLon / 2) * sin(dLon / 2)
            return 2 * r * asin(min(1, sqrt(a)))
        }
    }

    public var id: UUID
    public var name: String
    public var colorHex: String
    /// The number in the barcode, when it was read (or typed).
    public var code: String?
    public var symbology: Symbology?
    /// A small JPEG of the card (front side).
    public var photo: Data?
    public var addedBy: UUID?
    public var addedAt: Date
    public var sortIndex: Int
    /// Branches where the phone reminds you of the card (nil before any were chosen).
    public var places: [Place]?
    /// false = only the person who added it sees it (nil = shared, the default).
    public var shared: Bool?
    public var category: Category?

    public var kind: Category { category ?? .other }

    /// The known shop behind the card's name: its logo shows on the tile without being stored anywhere.
    public var store: LoyaltyStores.Store? { LoyaltyStores.store(named: name) }

    /// Whether dark text reads better than white on the card's colour lightened by `white` (0…1).
    public func needsDarkText(lightenedBy white: Double) -> Bool {
        guard let rgb = UInt32(colorHex.replacingOccurrences(of: "#", with: ""), radix: 16) else { return false }
        let parts = [rgb >> 16 & 255, rgb >> 8 & 255, rgb & 255].map { byte -> Double in
            let c = Double(byte) / 255 * (1 - white) + white
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        // Above this luminance black has the higher contrast.
        return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2] > 0.18
    }

    public var isSharedWithHousehold: Bool { shared != false }

    public init(id: UUID = UUID(), name: String, colorHex: String = "#5B8DEF", code: String? = nil,
                symbology: Symbology? = nil, photo: Data? = nil, addedBy: UUID? = nil, addedAt: Date = Date(),
                sortIndex: Int = 0, places: [Place]? = nil, shared: Bool? = nil, category: Category? = nil) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.code = code
        self.symbology = symbology
        self.photo = photo
        self.addedBy = addedBy
        self.addedAt = addedAt
        self.sortIndex = sortIndex
        self.places = places
        self.shared = shared
        self.category = category
    }

    /// iOS watches at most 20 places per app: the branches to watch, nearest first when we know
    /// where the phone is, so the shops you actually go to win.
    public static func placesToWatch(_ cards: [LoyaltyCard], nearLatitude lat: Double? = nil,
                                     longitude lon: Double? = nil, limit: Int = 20) -> [(card: LoyaltyCard, place: Place)] {
        var all: [(card: LoyaltyCard, place: Place)] = []
        for card in cards { for place in card.places ?? [] { all.append((card, place)) } }
        if let lat, let lon {
            all.sort { $0.place.distance(toLatitude: lat, longitude: lon) < $1.place.distance(toLatitude: lat, longitude: lon) }
        }
        return Array(all.prefix(limit))
    }

    /// Whether the app can draw the barcode itself (crisper than a photo at the scanner).
    public var canDrawCode: Bool {
        guard let code, !code.isEmpty, let symbology else { return false }
        switch symbology {
        case .ean13: return EAN.modules(code) != nil
        case .ean8: return EAN.modules(code) != nil
        case .other: return false
        default: return true
        }
    }
}

/// Czech shops, to name and colour a card from the text on its photo.
public enum LoyaltyStores {
    public struct Store: Hashable, Sendable {
        public let name: String
        public let colorHex: String
        public let category: LoyaltyCard.Category
        /// Words that give the shop away on a photo of its card.
        let keys: [String]
        /// Short or common words that only count in the card's name, not in the text on a photo.
        var nameKeys: [String] = []
        /// The shop's logo in the app's assets ("shop-lidl"), when the app has one.
        public var logo: String? = nil
    }

    public static let all: [Store] = [
        Store(name: "Albert", colorHex: "#00A0E2", category: .supermarket, keys: ["albert"], logo: "shop-albert"),
        Store(name: "Lidl", colorHex: "#0050AA", category: .supermarket, keys: ["lidl"], logo: "shop-lidl"),
        Store(name: "Kaufland", colorHex: "#E10915", category: .supermarket, keys: ["kaufland"], logo: "shop-kaufland"),
        Store(name: "Billa", colorHex: "#FFD400", category: .supermarket, keys: ["billa"], logo: "shop-billa"),
        Store(name: "Tesco", colorHex: "#00539F", category: .supermarket, keys: ["tesco", "clubcard"], logo: "shop-tesco"),
        Store(name: "Penny", colorHex: "#CD1414", category: .supermarket, keys: ["penny"], logo: "shop-penny"),
        Store(name: "Globus", colorHex: "#E2001A", category: .supermarket, keys: ["globus"], logo: "shop-globus"),
        Store(name: "dm", colorHex: "#002D72", category: .drugstore, keys: ["dm drogerie", "dm-drogerie", "active beauty"], nameKeys: ["dm"], logo: "shop-dm"),
        Store(name: "Rossmann", colorHex: "#C3002F", category: .drugstore, keys: ["rossmann"], logo: "shop-rossmann"),
        Store(name: "Teta", colorHex: "#E4007C", category: .drugstore, keys: ["teta"]),
        Store(name: "Dr.Max", colorHex: "#E30613", category: .pharmacy, keys: ["dr.max", "dr max", "drmax"], nameKeys: ["dr. max"]),
        Store(name: "Benu", colorHex: "#00A651", category: .pharmacy, keys: ["benu"]),
        Store(name: "IKEA", colorHex: "#0058A3", category: .home, keys: ["ikea"], logo: "shop-ikea"),
        Store(name: "Decathlon", colorHex: "#0082C3", category: .other, keys: ["decathlon"], logo: "shop-decathlon"),
        Store(name: "Hornbach", colorHex: "#F7A600", category: .home, keys: ["hornbach"]),
        Store(name: "OBI", colorHex: "#FF7E21", category: .home, keys: ["obi"], logo: "shop-obi"),
        Store(name: "Bauhaus", colorHex: "#E30613", category: .home, keys: ["bauhaus"], logo: "shop-bauhaus"),
        Store(name: "Pepco", colorHex: "#0A4DA2", category: .home, keys: ["pepco"], logo: "shop-pepco"),
        Store(name: "Tchibo", colorHex: "#1D1D1B", category: .other, keys: ["tchibo"], logo: "shop-tchibo"),
        Store(name: "Sephora", colorHex: "#000000", category: .fashion, keys: ["sephora"], logo: "shop-sephora"),
        Store(name: "Notino", colorHex: "#1D1D1B", category: .fashion, keys: ["notino"]),
        Store(name: "Douglas", colorHex: "#9BDCD2", category: .fashion, keys: ["douglas"], logo: "shop-douglas"),
        Store(name: "Rohlik", colorHex: "#4CAF50", category: .supermarket, keys: ["rohlik"], nameKeys: ["rohlik.cz"]),
        Store(name: "Makro", colorHex: "#003D7C", category: .supermarket, keys: ["makro"], logo: "shop-makro"),
        Store(name: "Coop", colorHex: "#E2001A", category: .supermarket, keys: ["coop"]),
        Store(name: "Flying Tiger", colorHex: "#E2001A", category: .home, keys: ["flying tiger"], nameKeys: ["tiger"], logo: "shop-flyingtiger"),
        Store(name: "H&M", colorHex: "#E50010", category: .fashion, keys: ["h&m"], nameKeys: ["hm", "h & m"], logo: "shop-hm"),
        Store(name: "CCC", colorHex: "#E30613", category: .fashion, keys: ["ccc"]),
        Store(name: "Tescoma", colorHex: "#E2001A", category: .home, keys: ["tescoma"], logo: "shop-tescoma"),
        Store(name: "Pilulka", colorHex: "#00A99D", category: .pharmacy, keys: ["pilulka"]),
        Store(name: "JYSK", colorHex: "#143C8A", category: .home, keys: ["jysk"]),
        Store(name: "Action", colorHex: "#0071CE", category: .home, keys: [], nameKeys: ["action"]),
        Store(name: "Alza", colorHex: "#1E5A0F", category: .other, keys: ["alza", "alza.cz"]),
        Store(name: "C&A", colorHex: "#0A3C8C", category: .fashion, keys: ["c&a"]),
        Store(name: "Deichmann", colorHex: "#00754A", category: .fashion, keys: ["deichmann"]),
        Store(name: "New Yorker", colorHex: "#1D1D1B", category: .fashion, keys: ["new yorker"]),
        Store(name: "Yves Rocher", colorHex: "#00694B", category: .fashion, keys: ["yves rocher"]),
        Store(name: "Intersport", colorHex: "#004B93", category: .fashion, keys: ["intersport"]),
    ]

    /// The shop whose name appears in the recognised text (whole words only), else nil.
    public static func guess(in texts: [String]) -> Store? {
        let words = searchable(texts.joined(separator: " "))
        return all.first { store in store.keys.contains { words.contains(" " + $0 + " ") } }
    }

    /// The shop a card with this name belongs to ("Lidl Plus" → Lidl, "dm" → dm).
    public static func store(named name: String) -> Store? {
        let words = searchable(name)
        return guess(in: [name]) ?? all.first { store in store.nameKeys.contains { words.contains(" " + $0 + " ") } }
    }

    private static func searchable(_ text: String) -> String {
        " " + text
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ"))
            .lowercased()
            .map { $0.isLetter || $0.isNumber || "&.-".contains($0) ? $0 : " " }
            .reduce(into: "") { $0.append($1) } + " "
    }

    /// A pleasant colour for a shop we don't know, stable for its name.
    public static func color(for name: String) -> String {
        if let store = store(named: name) { return store.colorHex }
        let palette = ["#5B8DEF", "#F06292", "#4DB6AC", "#FFB74D", "#9575CD", "#81C784", "#E57373", "#64B5F6"]
        let sum = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return palette[sum % palette.count]
    }
}

/// EAN-13 / EAN-8, drawn by the app (Core Image has no EAN generator).
public enum EAN {
    private static let l = ["0001101", "0011001", "0010011", "0111101", "0100011",
                            "0110001", "0101111", "0111011", "0110111", "0001011"]
    private static let g = ["0100111", "0110011", "0011011", "0100001", "0011101",
                            "0111001", "0000101", "0010001", "0001001", "0010111"]
    private static let r = ["1110010", "1100110", "1101100", "1000010", "1011100",
                            "1001110", "1010000", "1000100", "1001000", "1110100"]
    private static let parity = ["LLLLLL", "LLGLGG", "LLGGLG", "LLGGGL", "LGLLGG",
                                 "LGGLLG", "LGGGLL", "LGLGLG", "LGLGGL", "LGGLGL"]

    /// The check digit for the digits before it.
    public static func checkDigit(_ digits: [Int]) -> Int {
        let sum = digits.reversed().enumerated().reduce(0) { $0 + $1.element * ($1.offset % 2 == 0 ? 3 : 1) }
        return (10 - sum % 10) % 10
    }

    /// Bars as true (black) / false (white) modules, without quiet zones; nil when the code
    /// isn't a valid EAN-13 or EAN-8.
    public static func modules(_ code: String) -> [Bool]? {
        let digits = code.compactMap(\.wholeNumberValue)
        guard digits.count == code.count, digits.count == 13 || digits.count == 8,
              checkDigit(Array(digits.dropLast())) == digits.last else { return nil }
        var bits = "101"
        if digits.count == 13 {
            let pattern = Array(parity[digits[0]])
            for i in 1...6 { bits += pattern[i - 1] == "L" ? l[digits[i]] : g[digits[i]] }
            bits += "01010"
            for i in 7...12 { bits += r[digits[i]] }
        } else {
            for i in 0..<4 { bits += l[digits[i]] }
            bits += "01010"
            for i in 4..<8 { bits += r[digits[i]] }
        }
        bits += "101"
        return bits.map { $0 == "1" }
    }
}
