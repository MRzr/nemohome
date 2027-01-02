import Foundation

public enum CzechGender: String, CaseIterable, Sendable {
    case female, male
}

/// Czech forms of first names: "Barbora" → "Barboro" (addressing), "Matěj" → "Matějem" (za kým),
/// and whether the name is a woman's. Rules for common names; whoever gets a wrong form can set
/// their own in the profile.
public enum CzechName {
    private static let maleInA: Set<String> = [
        "honza", "jirka", "kuba", "pepa", "franta", "tonda", "vojta", "ondra", "standa", "láďa", "jára", "jarda",
        "míra", "mirda", "péťa", "peťa", "zdenda", "venca", "ruda", "slávka", "béda", "fanda", "kája", "honzíka",
        "nikola", "saša", "luka", "sláva", "olda", "libča", "štěpa", "martínek", "tomča", "vláďa", "jenda", "joska",
    ]
    private static let femaleOther: Set<String> = [
        "ester", "dagmar", "karin", "ingrid", "nikol", "miriam", "carmen", "ruth", "viki", "niki", "elen", "helen",
        "karolin", "iris", "doris", "jennifer", "vivien", "noemi", "naomi", "betty", "emily", "máří", "mary", "lili", "kim",
    ]

    public static func gender(of name: String) -> CzechGender {
        let key = first(name).lowercased()
        if maleInA.contains(key) { return .male }
        if femaleOther.contains(key) { return .female }
        if key.hasSuffix("a") { return .female }
        if key.hasSuffix("ie") || key.hasSuffix("ce") || key.hasSuffix("oe") || key.hasSuffix("še") || key.hasSuffix("le") { return .female }
        return .male
    }

    /// 5th case: "Ahoj, Barboro".
    public static func vocative(_ name: String, gender: CzechGender? = nil) -> String {
        let n = name.trimmingCharacters(in: .whitespaces)
        // Only plain one-word names; "Babička Jana" or an emoji stays as written.
        guard isPlain(n) else { return n }
        let key = n.lowercased()
        if key.hasSuffix("a") { return n.dropLast() + "o" }
        guard (gender ?? Self.gender(of: n)) == .male, endsWithConsonant(key) else { return n }
        if let stem = withoutE(n) { return stem + (key.hasSuffix("k") ? "ku" : "le") }
        if ends(key, ["k", "g", "h"]) { return n + "u" }
        if ends(key, ["š", "č", "ř", "ž", "c", "j", "s", "x", "z", "el"]) { return n + "i" }
        if key.hasSuffix("r"), let before = key.dropLast().last, !vowels.contains(before) { return n.dropLast() + "ře" }
        return n + "e"
    }

    /// 7th case: "letí za Matějem".
    public static func instrumental(_ name: String, gender: CzechGender? = nil) -> String {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard isPlain(n) else { return n }
        let key = n.lowercased()
        if key.hasSuffix("ia") { return n.dropLast() + "í" }
        if key.hasSuffix("a") { return n.dropLast() + "ou" }
        if (gender ?? Self.gender(of: n)) == .female {
            return key.hasSuffix("e") ? n.dropLast() + "í" : n
        }
        if key.hasSuffix("í") { return n + "m" }
        guard endsWithConsonant(key) else { return n }
        if let stem = withoutE(n) { return stem + (key.hasSuffix("k") ? "kem" : "lem") }
        return n + "em"
    }

    private static let vowels: Set<Character> = ["a", "á", "e", "é", "ě", "i", "í", "o", "ó", "u", "ú", "ů", "y", "ý"]

    private static func first(_ name: String) -> String {
        name.split(separator: " ").first.map(String.init) ?? name
    }

    private static func isPlain(_ name: String) -> Bool {
        name.count > 1 && name.allSatisfy(\.isLetter)
    }

    private static func endsWithConsonant(_ key: String) -> Bool {
        key.last.map { !vowels.contains($0) } ?? false
    }

    private static func ends(_ key: String, _ endings: [String]) -> Bool { endings.contains { key.hasSuffix($0) } }

    /// "Marek" → "Mar", "Zdeněk" → "Zdeň", "Pavel" → "Pav" (the e that drops out).
    private static func withoutE(_ name: String) -> String? {
        let key = name.lowercased()
        if key == "pavel" || key == "karel" { return String(name.dropLast(2)) }
        guard key.count > 3 else { return nil }
        if key.hasSuffix("něk") { return name.dropLast(3) + "ň" }
        if key.hasSuffix("ek") { return String(name.dropLast(2)) }
        return nil
    }
}

extension HouseholdMember {
    /// What the person chose in their profile, otherwise guessed from the name.
    public var gender: CzechGender {
        get { genderRaw.flatMap(CzechGender.init) ?? CzechName.gender(of: displayName) }
        set { genderRaw = newValue == CzechName.gender(of: displayName) ? nil : newValue.rawValue }
    }

    /// "Ahoj, Barboro".
    public var addressed: String {
        if let salutation, !salutation.trimmingCharacters(in: .whitespaces).isEmpty { return salutation }
        return CzechName.vocative(displayName, gender: gender)
    }

    /// "za Matějem".
    public var nameInstrumental: String { CzechName.instrumental(displayName, gender: gender) }

    /// "splnil" → "splnila" for a woman.
    public func past(_ verb: String) -> String { gender == .female ? verb + "a" : verb }
}
