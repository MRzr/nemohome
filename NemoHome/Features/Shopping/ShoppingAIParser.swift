import SwiftUI
import NemoCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Turns a dictated sentence into shopping items with Apple Intelligence, on the iPhone
/// ("chci koupit tuňáka, rýži a dvě mléka" → Tuňák, Rýže, Mléko · 2 ks). The names are then
/// matched to the household's own items and the catalogue. Without Apple Intelligence (or if it
/// fails) the built-in rules in `ShoppingList.parseDictation` are used.
@MainActor
@Observable
final class ShoppingAIParser {
    private(set) var items: [(name: String, note: String)]?
    private(set) var isWorking = false
    /// The transcript the current `items` belong to.
    private(set) var source = ""

    static var isAvailable: Bool { AIRoomSuggester.isAvailable }

    func parse(_ transcript: String, known: [ShoppingItem]) async {
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.isAvailable, !text.isEmpty, text != source else { return }
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            isWorking = true
            defer { isWorking = false }
            let own = known.sorted { $0.timesBought > $1.timesBought }.prefix(40).map(\.name)
            let ownLine = own.isEmpty ? "" : " The family usually buys: \(own.joined(separator: ", ")). Prefer these exact names."
            do {
                let session = LanguageModelSession(instructions: """
                    You turn a Czech spoken shopping request into a shopping list. \
                    Ignore filler words like "chci koupit", "potřebuju", "a taky", "prosím". \
                    Write each item in Czech in its basic dictionary form as written on a shopping list \
                    (nominative), with a capital first letter: "tuňáka" → "Tuňák", "rýži" → "Rýže", \
                    "dvě mléka" → "Mléko". Never merge two different things into one item. \
                    Put the amount into the note: "2 ks", "1 kg", "500 g", "3 l", or a short detail \
                    like "bez laktózy"; leave the note empty when nothing was said.
                    """)
                let response = try await session.respond(
                    to: "Spoken request: \"\(text)\".\(ownLine)",
                    generating: GeneratedShopping.self)
                guard !Task.isCancelled else { return }
                var seen = Set<String>()
                items = response.content.items.compactMap { item in
                    let raw = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !raw.isEmpty else { return nil }
                    let name = GroceryCatalog.baseName(raw, known: known) ?? (raw.prefix(1).uppercased() + raw.dropFirst())
                    guard seen.insert(ShoppingItem.key(name)).inserted else { return nil }
                    return (name, item.note.trimmingCharacters(in: .whitespacesAndNewlines))
                }
                source = text
            } catch {
                items = nil   // fall back to the built-in rules
            }
        }
        #endif
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable
struct GeneratedShopping {
    @Guide(description: "Every separate thing to buy, in the order it was said")
    var items: [GeneratedShoppingItem]
}

@available(iOS 26.0, *)
@Generable
struct GeneratedShoppingItem {
    @Guide(description: "Czech name in basic dictionary form with a capital letter, e.g. Mléko, Tuňák, Rýže")
    var name: String
    @Guide(description: "Amount like '2 ks', '1 kg', '500 g' or a short detail; empty when none was said")
    var note: String
}
#endif
