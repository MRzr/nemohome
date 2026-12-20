import Foundation

/// Reads a shopping list shared as text by another app, above all Cookidoo (Thermomix):
/// "300 g mrkve", "Mouka hladká 500 g", "2 cibule", "• česnek (2 stroužky)". Headings, links,
/// empty and ticked lines are skipped, amounts go into the note, names get their dictionary form
/// from the household's items and the catalogue ("mrkve" → "Mrkev"), and the same thing from
/// several recipes becomes one item ("200 g + 100 g").
public enum ShoppingImport {
    public struct Line: Hashable, Sendable {
        public var name: String
        public var note: String
    }

    /// Units recipes use, longest first so "kg" wins over "g".
    static let units: [String] = [
        "polévkové lžíce", "polévková lžíce", "čajové lžičky", "čajová lžička",
        "lžičky", "lžička", "lžiček", "lžíce", "lžic", "hrnky", "hrnek", "hrnků", "špetky", "špetka",
        "stroužky", "stroužek", "stroužků", "svazky", "svazek", "svazku", "plechovky", "plechovka", "plechovek",
        "konzervy", "konzerva", "balení", "bal.", "kostky", "kostka", "kostek", "plátky", "plátek", "plátků",
        "snítky", "snítka", "snítek", "větvičky", "větvička", "hrsti", "hrst", "sáčky", "sáček", "sáčků",
        "kelímky", "kelímek", "lahve", "lahev", "listy", "list", "kusy", "kusů", "kus", "ks",
        "dkg", "kg", "mg", "g", "ml", "dl", "cl", "l", "tbsp", "tsp", "pinch",
    ]

    /// Lines that are headings of the list or its aisles, not things to buy.
    static let headings: Set<String> = {
        var set: Set<String> = ["nakupni seznam", "muj nakupni seznam", "shopping list", "cookidoo", "thermomix",
                                "ingredience", "suroviny", "ostatni", "nakup", "seznam"]
        for category in GroceryCategory.allCases { set.insert(ShoppingItem.key(category.czech)) }
        for extra in ["ovoce", "zelenina", "pecivo", "mlecne vyrobky", "maso", "ryby", "koreni", "napoje",
                      "mrazene potraviny", "trvanlive potraviny", "konzervy", "pecivo a chleb", "drogerie",
                      "mlecne vyrobky a vejce", "maso a ryby", "koreni a dochucovadla", "peceni", "zakladni potraviny"] {
            set.insert(extra)
        }
        return set
    }()

    public static func parse(_ text: String, known: [ShoppingItem] = []) -> [Line] {
        var lines: [Line] = []
        var lastIndex: Int?
        for raw in text.components(separatedBy: .newlines) {
            guard var line = clean(raw) else { lastIndex = nil; continue }
            // A line with only an amount belongs to the thing above it ("Mouka" / "500 g").
            if let amount = wholeAmount(line) {
                if let i = lastIndex { lines[i].note = join(lines[i].note, amount) }
                continue
            }
            var notes: [String] = []
            // "(2 stroužky)" or "(na posypání)" → note.
            while let open = line.firstIndex(of: "("), let close = line[open...].firstIndex(of: ")") {
                let inside = line[line.index(after: open)..<close].trimmingCharacters(in: .whitespaces)
                if !inside.isEmpty { notes.append(inside) }
                line.removeSubrange(open...close)
            }
            // "cibule, nakrájená" → note after the comma.
            // (Not the decimal comma of "0,5 kg".)
            if let comma = line.range(of: #",(?!\d)"#, options: .regularExpression) {
                let rest = line[comma.upperBound...].trimmingCharacters(in: .whitespaces)
                if !rest.isEmpty { notes.append(rest) }
                line = String(line[..<comma.lowerBound])
            }
            line = line.trimmingCharacters(in: .whitespaces)
            var amount: String?
            if let (found, rest) = leadingAmount(line) { amount = found; line = rest }
            else if let (found, rest) = trailingAmount(line) { amount = found; line = rest }
            line = line.trimmingCharacters(in: CharacterSet(charactersIn: " -–:;.").union(.whitespaces))
            guard line.count >= 2, line.contains(where: \.isLetter) else { continue }
            let name = GroceryCatalog.baseName(line, known: known) ?? (line.prefix(1).uppercased() + line.dropFirst())
            let note = ([amount].compactMap { $0 } + notes).joined(separator: ", ")
            if let i = lines.firstIndex(where: { ShoppingItem.key($0.name) == ShoppingItem.key(name) }) {
                lines[i].note = join(lines[i].note, note)
                lastIndex = i
            } else {
                lines.append(Line(name: name, note: note))
                lastIndex = lines.count - 1
            }
        }
        return lines
    }

    /// The line without bullets and check boxes; nil for lines to skip.
    static func clean(_ raw: String) -> String? {
        var line = raw.trimmingCharacters(in: .whitespaces)
        if line.isEmpty { return nil }
        let lower = line.lowercased()
        // Ticked off in the other app, or a link.
        if ["[x]", "✓", "✔", "☑", "✅"].contains(where: { lower.hasPrefix($0) }) { return nil }
        if lower.contains("http://") || lower.contains("https://") || lower.contains("www.") || lower.contains("cookidoo.") { return nil }
        for prefix in ["[ ]", "- [ ]", "* [ ]", "☐", "□", "▢", "○", "◯", "•", "·", "◦", "▪", "‣", "-", "–", "—", "*", "+"] {
            if line.hasPrefix(prefix) { line = String(line.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces) }
        }
        // "1. mrkev" – a numbered list, not an amount.
        if let match = line.range(of: #"^\d+\.\s+"#, options: .regularExpression) { line.removeSubrange(match) }
        line = line.trimmingCharacters(in: .whitespaces)
        if line.isEmpty || line.hasSuffix(":") { return nil }
        if headings.contains(ShoppingItem.key(line)) { return nil }
        return line
    }

    private static let number = #"(?:\d+\s*[½¼¾⅓⅔]|\d+(?:[.,]\d+)?(?:\s*[-–]\s*\d+(?:[.,]\d+)?)?|[½¼¾⅓⅔])"#

    private static var unitPattern: String {
        units.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|")
    }

    /// "300 g mrkve" → ("300 g", "mrkve"); "2 cibule" → ("2 ks", "cibule"); "špetka soli" → ("špetka", "soli").
    static func leadingAmount(_ line: String) -> (String, String)? {
        let pattern = "^(\(number))\\s*(?:(\(unitPattern))(?=\\s|$))?\\s+(.+)$"
        if let parts = groups(pattern, in: line) {
            let unit = parts[1].isEmpty ? "ks" : parts[1]
            return (format(parts[0], unit), parts[2])
        }
        let unitOnly = "^(\(unitPattern))\\s+(.+)$"
        if let parts = groups(unitOnly, in: line), ["špetka", "hrst", "svazek", "trochu"].contains(parts[0].lowercased()) {
            return (parts[0].lowercased(), parts[1])
        }
        return nil
    }

    /// "Mouka hladká 500 g" → ("500 g", "Mouka hladká").
    static func trailingAmount(_ line: String) -> (String, String)? {
        let pattern = "^(.+?)\\s+(\(number))\\s*(\(unitPattern))?\\.?$"
        guard let parts = groups(pattern, in: line) else { return nil }
        return (format(parts[1], parts[2].isEmpty ? "ks" : parts[2]), parts[0])
    }

    /// A line that is only an amount ("500 g", "2 ks").
    static func wholeAmount(_ line: String) -> String? {
        let pattern = "^(\(number))\\s*(\(unitPattern))?\\.?$"
        guard let parts = groups(pattern, in: line) else { return nil }
        return format(parts[0], parts[1].isEmpty ? "ks" : parts[1])
    }

    private static func format(_ amount: String, _ unit: String) -> String {
        let clean = amount.replacingOccurrences(of: " ", with: "")
        return "\(clean) \(unit == "kus" || unit == "kusy" || unit == "kusů" ? "ks" : unit)"
    }

    private static func groups(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (1..<match.numberOfRanges).map { index in
            Range(match.range(at: index), in: text).map { String(text[$0]) } ?? ""
        }
    }

    private static func join(_ a: String, _ b: String) -> String {
        ShoppingQuantity.sum(a, b)
    }
}

extension NemoStorage {
    private static let pendingImportKey = "pendingShoppingImport"

    /// Text shared to NEMO from another app (the share extension), waiting for the app to show it.
    public static func queueShoppingImport(_ text: String) {
        let defaults = UserDefaults(suiteName: appGroup) ?? .standard
        let earlier = defaults.string(forKey: pendingImportKey) ?? ""
        defaults.set(earlier.isEmpty ? text : earlier + "\n" + text, forKey: pendingImportKey)
    }

    /// The waiting shared text, taken out so it is shown only once.
    public static func takeShoppingImport() -> String? {
        let defaults = UserDefaults(suiteName: appGroup) ?? .standard
        guard let text = defaults.string(forKey: pendingImportKey), !text.isEmpty else { return nil }
        defaults.removeObject(forKey: pendingImportKey)
        return text
    }
}
