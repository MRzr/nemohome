import Foundation

/// Picks the matching SF Symbol for a room from its (Czech) name, so every room gets
/// its own Apple icon instead of the generic house.
public enum RoomIcons {
    /// Keyword stems (lower-case, without diacritics) → SF Symbol. First match wins.
    static let table: [([String], String)] = [
        (["kuchyn", "kuchyň", "jidel", "spiz"], "fork.knife"),
        (["obyvak", "obyvaci", "salon"], "sofa"),
        (["dets", "deti", "detsk", "hrac"], "teddybear"),
        (["loznic", "spaln"], "bed.double"),
        (["koupel", "sprch"], "shower"),
        (["zachod", "toalet", "wc"], "toilet"),
        (["chodb", "predsin", "vstup", "zadver", "hala"], "door.left.hand.open"),
        (["pracovn", "kancel", "studov", "office"], "desktopcomputer"),
        (["technick", "kotel", "dilna"], "wrench.and.screwdriver"),
        (["zahrad", "zahon", "dvorek", "dvur"], "leaf"),
        (["garaz", "auto", "parkov"], "car"),
        (["pradeln", "pracka", "susar"], "washer"),
        (["satn", "skrin"], "tshirt"),
        (["balkon", "teras", "lodzi"], "sun.max"),
        (["sklep", "sklad", "puda", "komor"], "archivebox"),
        (["schod"], "stairs"),
        (["knihov"], "books.vertical"),
        (["posilov", "fitness", "gym", "cvic"], "dumbbell"),
        (["pes", "kock", "zvire", "mazl"], "pawprint"),
        (["kytk", "rostlin", "skleni"], "camera.macro"),
    ]

    /// The symbol matching the name, or nil when nothing fits.
    public static func suggestedSymbol(for name: String) -> String? {
        let key = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ"))
            .lowercased()
        guard !key.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        for (stems, symbol) in table {
            for stem in stems {
                let s = stem.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
                if key.contains(s) { return symbol }
            }
        }
        return nil
    }
}
