import Foundation

/// The amount at the start of a shopping note ("2×", "500 g", "1 l bez laktózy"): presets to
/// pick from in the item's detail, and +/− that keep the unit.
public enum ShoppingQuantity {
    public static let units = ["×", "ks", "g", "kg", "ml", "l", "balení"]
    public static let presets = ["1×", "2×", "3×", "4×", "6×", "10×", "100 g", "250 g", "500 g", "1 kg", "1 l", "2 l", "1 balení"]

    /// Splits "500 g bez lepku" into (500, "g", "bez lepku"); a note without an amount has nil.
    public static func parse(_ note: String) -> (amount: Int?, unit: String, rest: String) {
        let text = note.trimmingCharacters(in: .whitespaces)
        let digits = text.prefix { $0.isNumber }
        guard let amount = Int(digits) else { return (nil, "", text) }
        var tail = text.dropFirst(digits.count).trimmingCharacters(in: .whitespaces)
        var unit = ""
        // Longest unit first so "kg" isn't read as "g"... and "ks" stays whole.
        for candidate in units.sorted(by: { $0.count > $1.count }) where tail.hasPrefix(candidate) {
            let after = tail.dropFirst(candidate.count)
            if after.isEmpty || after.first == " " || candidate == "×" {
                unit = candidate
                tail = after.trimmingCharacters(in: .whitespaces)
                break
            }
        }
        return (amount, unit, tail)
    }

    public static func format(amount: Int, unit: String, rest: String) -> String {
        let quantity = unit == "×" || unit.isEmpty ? "\(amount)\(unit.isEmpty ? "×" : unit)" : "\(amount) \(unit)"
        return rest.isEmpty ? quantity : quantity + " " + rest
    }

    /// Picks a preset, keeping any other words of the note ("bez laktózy").
    public static func apply(preset: String, to note: String) -> String {
        let rest = parse(note).rest
        return rest.isEmpty ? preset : preset + " " + rest
    }

    /// +1/−1 (by 100 for grams and millilitres); below the smallest step the amount goes away.
    public static func step(_ note: String, by direction: Int) -> String {
        let parsed = parse(note)
        guard let amount = parsed.amount else {
            return direction > 0 ? format(amount: 2, unit: "×", rest: parsed.rest) : note
        }
        let size = (parsed.unit == "g" || parsed.unit == "ml") ? 100 : 1
        let next = amount + direction * size
        if next < size { return parsed.rest }
        return format(amount: next, unit: parsed.unit, rest: parsed.rest)
    }

    /// The note without its amounts, for when the thing is bought: "2 ks" → "", "1 l bez laktózy" →
    /// "bez laktózy", "bio, 500 g" → "bio". Percentages ("3,5 % tuku") are not amounts.
    public static func withoutAmount(_ note: String) -> String {
        let units = (Array(measures.keys) + ["x", "balení", "balíček", "balíčky", "balíčků", "krabice", "krabic",
                                             "lahev", "láhev", "lahve", "láhve", "lahví", "plechovka", "plechovky", "plechovek"])
            .sorted { $0.count > $1.count }.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|")
        let number = #"(?:[1-9]\d*(?:[.,/]\d+)?|0[.,]\d+|[½¼¾])"#
        let amount = #"^(?:cca\s+)?"# + number + #"(?:\s*[-–]\s*"# + number + #")?(?:\s*(?:"# + units + #"))?(?=\s|$)(?!\s*%)\s*"#
        // Parts are divided by commas (not decimal ones, "0,5 kg") and by " + " from adding amounts up.
        return note.replacingOccurrences(of: #",(?!\d)|\s\+\s"#, with: "\n", options: .regularExpression)
            .components(separatedBy: "\n")
            .map { part in
                part.trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: amount, with: "", options: [.regularExpression, .caseInsensitive])
            }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }

    // MARK: - Adding amounts up

    /// Units that can be added up, with their size in the base unit (g, ml, ks). Spoons, cups,
    /// pinches and cloves are estimates (`approx`), so sums with them get "cca".
    private static let measures: [String: (base: String, factor: Double, approx: Bool)] = [
        "g": ("g", 1, false), "dkg": ("g", 10, false), "kg": ("g", 1000, false), "mg": ("g", 0.001, false),
        "ml": ("ml", 1, false), "cl": ("ml", 10, false), "dl": ("ml", 100, false), "l": ("ml", 1000, false),
        "ks": ("ks", 1, false), "×": ("ks", 1, false), "kus": ("ks", 1, false), "kusy": ("ks", 1, false), "kusů": ("ks", 1, false),
        "lžíce": ("ml", 15, true), "lžic": ("ml", 15, true), "lžička": ("ml", 5, true), "lžičky": ("ml", 5, true),
        "lžiček": ("ml", 5, true), "hrnek": ("ml", 240, true), "hrnky": ("ml", 240, true), "hrnků": ("ml", 240, true),
        "špetka": ("g", 0.5, true), "špetky": ("g", 0.5, true), "hrst": ("g", 30, true), "hrsti": ("g", 30, true),
        "plátek": ("g", 20, true), "plátky": ("g", 20, true), "plátků": ("g", 20, true),
        "stroužek": ("g", 5, true), "stroužky": ("g", 5, true), "stroužků": ("g", 5, true),
        "svazek": ("g", 40, true), "svazky": ("g", 40, true),
    ]

    /// "300 g" + "200 g" → "500 g", "600 g" + "0,5 kg" → "1,1 kg", "2 ks" + "2 ks" → "4 ks",
    /// "100 g" + "2 lžíce" → "cca 130 g" (Nemo's estimate). Other words of the notes are kept
    /// ("300 g, na posypání"). Pieces and weights can't be compared: "2 ks + 100 g".
    public static func sum(_ a: String, _ b: String) -> String {
        let a = a.trimmingCharacters(in: .whitespaces), b = b.trimmingCharacters(in: .whitespaces)
        if a.isEmpty { return b }
        if b.isEmpty || a == b && measured(a) == nil { return a }
        guard let left = measured(a), let right = measured(b) else {
            // One side with only words ("na posypání"): keep the amount, add the words.
            if let left = measured(a), !b.contains(where: \.isNumber) { return withRest(a, extra: b, left.rest) }
            if let right = measured(b), !a.contains(where: \.isNumber) { return withRest(b, extra: a, right.rest) }
            return a + " + " + b
        }
        guard let l = measures[left.unit], let r = measures[right.unit] else { return a + " + " + b }
        let approx = l.approx || r.approx || left.approx || right.approx
        // Weight and volume are close enough in a kitchen when one side is a guess anyway.
        let kitchen: Set<String> = ["g", "ml"]
        guard l.base == r.base || (approx && kitchen.contains(l.base) && kitchen.contains(r.base)) else {
            return a + " + " + b
        }
        var rests: [String] = []
        for rest in [left.rest, right.rest] where !rest.isEmpty && !rests.contains(rest) { rests.append(rest) }
        let quantity: String
        if left.unit == right.unit {
            quantity = number(left.value + right.value) + " " + left.unit
        } else {
            let total = left.value * l.factor + right.value * r.factor
            // The unit of the exact side wins ("100 g" + "2 lžíce" → grams).
            let base = !l.approx ? l.base : (!r.approx ? r.base : l.base)
            quantity = metric(total, base)
        }
        let estimated = left.approx || right.approx || (left.unit != right.unit && (l.approx || r.approx))
        return (estimated ? "cca " : "") + quantity + (rests.isEmpty ? "" : ", " + rests.joined(separator: ", "))
    }

    /// 1300 g → "1,3 kg", 35 ml → "35 ml", 0.5 ks → "1 ks"; rounded like a recipe would be.
    public static func metric(_ value: Double, _ base: String) -> String {
        switch base {
        case "g", "ml":
            if value >= 1000 { return number((value / 100).rounded() / 10) + (base == "g" ? " kg" : " l") }
            let step: Double = value < 10 ? 1 : (value < 100 ? 5 : 10)
            return number(max(step == 1 ? 1 : step, (value / step).rounded() * step)) + " " + base
        default:
            return number(max(1, value.rounded())) + " " + base
        }
    }

    /// "cca 300 g, na posypání" → (300, "g", "na posypání", approx); nil when the note doesn't start with an amount and unit.
    static func measured(_ note: String) -> (value: Double, unit: String, rest: String, approx: Bool)? {
        var text = note
        let approx = text.hasPrefix("cca ")
        if approx { text = String(text.dropFirst(4)) }
        let units = measures.keys.sorted { $0.count > $1.count }
            .map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|")
        guard let regex = try? NSRegularExpression(pattern: #"^(\d+(?:[.,]\d+)?)\s*("# + units + #")(?=[\s,]|$)[,\s]*(.*)$"#),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let valueRange = Range(match.range(at: 1), in: text),
              let unitRange = Range(match.range(at: 2), in: text),
              let value = Double(text[valueRange].replacingOccurrences(of: ",", with: ".")) else { return nil }
        let rest = Range(match.range(at: 3), in: text).map { String(text[$0]) } ?? ""
        return (value, String(text[unitRange]), rest.trimmingCharacters(in: .whitespaces), approx)
    }

    private static func withRest(_ note: String, extra: String, _ rest: String) -> String {
        rest.contains(extra) ? note : note + ", " + extra
    }

    /// 1.5 → "1,5", 2.0 → "2", at most two decimals.
    private static func number(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        if rounded == rounded.rounded() { return String(Int(rounded)) }
        return String(format: "%.2f", rounded)
            .replacingOccurrences(of: #"0+$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: ".", with: ",")
    }
}
