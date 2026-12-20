import SwiftUI
import NemoCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Turns a dictated sentence into shopping items with Apple Intelligence on the iPhone, or with
/// Claude in the cloud when the iPhone has no Apple Intelligence and a key is saved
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
    /// Why the cloud didn't help this time (shown under the list); nil when all is well.
    private(set) var problem: String?

    enum Engine { case apple, claude }

    /// Apple Intelligence when the iPhone has it (on the device, free), else Claude in the cloud
    /// when a key is saved and the switch in Settings › Funkce is on.
    static var engine: Engine? {
        if AIRoomSuggester.isAvailable { return .apple }
        if AppFeature.cloudDictation.isOn && ClaudeKey.isSet { return .claude }
        return nil
    }

    static var isAvailable: Bool { engine != nil }

    func parse(_ transcript: String, known: [ShoppingItem]) async {
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let engine = Self.engine, !text.isEmpty, text != source else { return }
        let own = known.sorted { $0.timesBought > $1.timesBought }.prefix(40).map(\.name)
        isWorking = true
        defer { isWorking = false }
        let raw: [(String, String)]?
        switch engine {
        case .apple: raw = await apple(text, own: own)
        case .claude: raw = await claude(text, own: own)
        }
        guard !Task.isCancelled else { return }
        guard let raw else { items = nil; return }   // fall back to the built-in rules
        var seen = Set<String>()
        items = raw.compactMap { (name: String, note: String) -> (name: String, note: String)? in
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            let matched = GroceryCatalog.baseName(trimmed, known: known) ?? (trimmed.prefix(1).uppercased() + trimmed.dropFirst())
            guard seen.insert(ShoppingItem.key(matched)).inserted else { return nil }
            return (matched, note.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        source = text
    }

    /// Aisle and icon for a thing neither the catalogue nor the word roots know, asked from Apple
    /// Intelligence or Claude. nil when no AI is available or it didn't answer.
    static func guessAisle(_ name: String) async -> (emoji: String, category: GroceryCategory)? {
        switch engine {
        case .apple?:
            #if canImport(FoundationModels)
            if #available(iOS 26.0, *) {
                let aisles = GroceryCategory.allCases.map { "\($0.rawValue) = \($0.czech)" }.joined(separator: ", ")
                let session = LanguageModelSession(instructions: """
                    You sort things on a Czech family shopping list into supermarket aisles: \(aisles). \
                    Pet food, flowers and gifts go to "other". Pick one single emoji that best shows the thing.
                    """)
                guard let answer = try? await session.respond(to: "Thing: \"\(name)\"", generating: GeneratedAisle.self),
                      let category = GroceryCategory(rawValue: answer.content.aisle) else { return nil }
                return (Self.oneEmoji(answer.content.emoji), category)
            }
            #endif
            return nil
        case .claude?:
            guard let key = ClaudeKey.value,
                  let answer = try? await ClaudeShoppingClient.guess(name, key: key),
                  let category = GroceryCategory(rawValue: answer.aisle) else { return nil }
            return (Self.oneEmoji(answer.emoji), category)
        case nil:
            return nil
        }
    }

    /// Names that are probably not Czech (English from Cookidoo or an American recipe) in Czech,
    /// from Apple Intelligence or Claude. Empty when no AI is available.
    static func translate(_ names: [String]) async -> [String: String] {
        guard !names.isEmpty else { return [:] }
        var result: [String: String] = [:]
        switch engine {
        case .apple?:
            #if canImport(FoundationModels)
            if #available(iOS 26.0, *) {
                let session = LanguageModelSession(instructions: """
                    You translate grocery names from a shopping list into Czech, as a Czech family writes them: \
                    basic form (nominative), capital first letter, no amounts. A Czech name is only put into that basic form.
                    """)
                for name in names.prefix(30) {
                    if let answer = try? await session.respond(to: "Name: \"\(name)\"", generating: GeneratedTranslation.self) {
                        result[name] = answer.content.czech
                    }
                }
            }
            #endif
        case .claude?:
            guard let key = ClaudeKey.value,
                  let answer = try? await ClaudeShoppingClient.translate(Array(names.prefix(60)), key: key) else { break }
            for item in answer { result[item.original] = item.czech }
        case nil:
            break
        }
        return result.filter { !$0.value.trimmingCharacters(in: .whitespaces).isEmpty && $0.key != $0.value }
    }

    /// The first emoji of an answer, or the cart when there is none.
    static func oneEmoji(_ text: String) -> String {
        text.first(where: { $0.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.properties.isEmoji && $0.value > 0x2000 } })
            .map(String.init) ?? GroceryCatalog.unknownEmoji
    }

    private func claude(_ text: String, own: [String]) async -> [(String, String)]? {
        guard let key = ClaudeKey.value else { return nil }
        do {
            let result = try await ClaudeShoppingClient.parse(text, own: own, key: key)
            problem = nil
            return result.map { ($0.name, $0.note) }
        } catch is CancellationError {
            return nil
        } catch let error as URLError where error.code == .cancelled {
            return nil
        } catch let error as URLError {
            problem = error.code == .notConnectedToInternet ? "Bez internetu, seznam je podle vlastních pravidel." : nil
            return nil
        } catch {
            problem = (error as? LocalizedError)?.errorDescription
            return nil
        }
    }

    private func apple(_ text: String, own: [String]) async -> [(String, String)]? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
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
                return response.content.items.map { ($0.name, $0.note) }
            } catch {
                return nil
            }
        }
        #endif
        return nil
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
struct GeneratedTranslation {
    @Guide(description: "The grocery name in Czech, basic form, capital first letter")
    var czech: String
}

@available(iOS 26.0, *)
@Generable
struct GeneratedAisle {
    @Guide(description: "The supermarket aisle", .anyOf(["produce", "bakery", "dairy", "meat", "deli", "frozen", "pantry", "sweets", "drinks", "drugstore", "household", "other"]))
    var aisle: String
    @Guide(description: "One single emoji that best shows the thing")
    var emoji: String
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
