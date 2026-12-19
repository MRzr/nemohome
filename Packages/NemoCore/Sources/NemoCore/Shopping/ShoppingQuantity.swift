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
}
