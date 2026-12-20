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

    // MARK: - Adding amounts up

    /// Units that can be added up, with their size in the base unit (g, ml, ks).
    private static let measures: [String: (base: String, factor: Double)] = [
        "g": ("g", 1), "dkg": ("g", 10), "kg": ("g", 1000), "mg": ("g", 0.001),
        "ml": ("ml", 1), "cl": ("ml", 10), "dl": ("ml", 100), "l": ("ml", 1000),
        "ks": ("ks", 1), "×": ("ks", 1), "kus": ("ks", 1), "kusy": ("ks", 1), "kusů": ("ks", 1),
    ]

    /// "300 g" + "200 g" → "500 g", "600 g" + "0,5 kg" → "1,1 kg", "2 ks" + "2 ks" → "4 ks". Other
    /// words of the notes are kept ("300 g, na posypání"). Amounts that can't be added (other
    /// units, "špetka") stay side by side: "2 lžíce + 100 g".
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
        guard let l = measures[left.unit], let r = measures[right.unit], l.base == r.base else {
            return a + " + " + b
        }
        let total = left.value * l.factor + right.value * r.factor
        var rests: [String] = []
        for rest in [left.rest, right.rest] where !rest.isEmpty && !rests.contains(rest) { rests.append(rest) }
        let quantity: String
        if left.unit == right.unit {
            quantity = number(total / l.factor) + " " + left.unit
        } else if l.base == "g" {
            quantity = total >= 1000 ? number(total / 1000) + " kg" : number(total) + " g"
        } else if l.base == "ml" {
            quantity = total >= 1000 ? number(total / 1000) + " l" : number(total) + " ml"
        } else {
            quantity = number(total) + " ks"
        }
        return ([quantity] + rests).joined(separator: ", ")
    }

    /// "300 g, na posypání" → (300, "g", "na posypání"); nil when the note doesn't start with an amount and unit.
    static func measured(_ note: String) -> (value: Double, unit: String, rest: String)? {
        guard let regex = try? NSRegularExpression(pattern: #"^(\d+(?:[.,]\d+)?)\s*(dkg|kg|mg|g|ml|cl|dl|l|ks|kusů|kusy|kus|×)(?=[\s,]|$)[,\s]*(.*)$"#),
              let match = regex.firstMatch(in: note, range: NSRange(note.startIndex..., in: note)),
              let valueRange = Range(match.range(at: 1), in: note),
              let unitRange = Range(match.range(at: 2), in: note),
              let value = Double(note[valueRange].replacingOccurrences(of: ",", with: ".")) else { return nil }
        let rest = Range(match.range(at: 3), in: note).map { String(note[$0]) } ?? ""
        return (value, String(note[unitRange]), rest.trimmingCharacters(in: .whitespaces))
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
