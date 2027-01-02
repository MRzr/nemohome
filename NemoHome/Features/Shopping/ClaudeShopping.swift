import SwiftUI
import Security
import NemoCore

/// The Anthropic API key for dictation, kept in this iPhone's Keychain (never in the shared
/// household data, backups or iCloud).
enum ClaudeKey {
    private static let service = "cz.nemohome.claude"
    private static let account = "api-key"

    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    static var value: String? {
        get {
            var q = query
            q[kSecReturnData as String] = true
            q[kSecMatchLimit as String] = kSecMatchLimitOne
            var result: AnyObject?
            guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess,
                  let data = result as? Data, let key = String(data: data, encoding: .utf8), !key.isEmpty else { return nil }
            return key
        }
        set {
            SecItemDelete(query as CFDictionary)
            guard let newValue, !newValue.isEmpty else { return }
            var q = query
            q[kSecValueData as String] = Data(newValue.utf8)
            q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(q as CFDictionary, nil)
        }
    }

    static var isSet: Bool { value != nil }

    /// "sk-ant-…abcd", to show which key is saved without showing it.
    static var masked: String? {
        value.map { "sk-ant-…" + String($0.suffix(4)) }
    }
}

/// Sends the dictated sentence to Claude and gets back a clean list (name + note).
/// Only the sentence and the household's usual item names are sent.
enum ClaudeShoppingClient {
    static let model = "claude-opus-5-5"
    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    struct Item: Decodable, Equatable {
        let name: String
        let note: String
    }

    enum Failure: LocalizedError {
        case badKey, noCredit, busy, refused, unreadable, http(Int)

        var errorDescription: String? {
            switch self {
            case .badKey: return "Klíč Claude nefunguje. Zkontroluj ho v Nastavení › Funkce."
            case .noCredit: return "Na účtu Claude došel kredit."
            case .busy: return "Claude je teď přetížený, seznam je podle vlastních pravidel."
            case .refused: return "Claude tenhle text nezpracoval."
            case .unreadable: return "Odpověď od Claude se nepodařilo přečíst."
            case .http(let code): return "Claude odpověděl chybou \(code)."
            }
        }
    }

    private static let instructions = """
        You turn a Czech spoken shopping request (speech-to-text, so words may be misheard) into a shopping list. \
        Ignore filler words like "chci koupit", "potřebuju", "a taky", "prosím", "ještě". \
        Write each item in Czech in its basic dictionary form as written on a shopping list (nominative), \
        with a capital first letter: "tuňáka" → "Tuňák", "rýži" → "Rýže", "dvě mléka" → "Mléko". \
        Fix obvious mishearings ("jogurd" → "Jogurt"). Split things said in one breath into separate items \
        ("mléko chleba vajíčka" → Mléko, Chléb, Vejce), but keep real multi-word products together \
        ("toaletní papír", "kokosové mléko"). Never merge two different things into one item. \
        Put the amount into the note: "2 ks", "1 kg", "500 g", "3 l", or a short detail like "bez laktózy"; \
        leave the note empty when nothing was said. When the family's usual item names are given, \
        use exactly that name for the same thing.
        """

    private static let schema: [String: Any] = [
        "type": "object",
        "properties": [
            "items": [
                "type": "array",
                "items": [
                    "type": "object",
                    "properties": ["name": ["type": "string"], "note": ["type": "string"]],
                    "required": ["name", "note"],
                    "additionalProperties": false,
                ],
            ],
        ],
        "required": ["items"],
        "additionalProperties": false,
    ]

    static func parse(_ text: String, own: [String], key: String) async throws -> [Item] {
        let ownLine = own.isEmpty ? "" : "\nThe family usually buys: \(own.joined(separator: ", "))."
        struct Payload: Decodable { let items: [Item] }
        let payload: Payload = try await ask(system: instructions, user: "Spoken request: \"\(text)\"\(ownLine)",
                                             schema: schema, key: key)
        return payload.items
    }

    /// Aisle and icon for a thing the app doesn't know ("Kapary" → Trvanlivé 🫙).
    struct Guess: Decodable, Equatable {
        let aisle: String
        let emoji: String
    }

    private static let guessSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "aisle": ["type": "string", "enum": GroceryCategory.allCases.map(\.rawValue)],
            "emoji": ["type": "string"],
        ],
        "required": ["aisle", "emoji"],
        "additionalProperties": false,
    ]

    static func guess(_ name: String, key: String) async throws -> Guess {
        let aisles = GroceryCategory.allCases.map { "\($0.rawValue) = \($0.czech)" }.joined(separator: ", ")
        return try await ask(
            system: """
                You sort things on a Czech family shopping list into supermarket aisles. \
                Aisles: \(aisles). Pick the aisle where a Czech supermarket sells it \
                (pet food, flowers and gifts go to "other"). Pick one single emoji that best shows the thing.
                """,
            user: "Thing: \"\(name)\"", schema: guessSchema, key: key)
    }

    struct Translation: Decodable, Equatable {
        let original: String
        let czech: String
    }

    private static let translationSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "items": [
                "type": "array",
                "items": [
                    "type": "object",
                    "properties": ["original": ["type": "string"], "czech": ["type": "string"]],
                    "required": ["original", "czech"],
                    "additionalProperties": false,
                ],
            ],
        ],
        "required": ["items"],
        "additionalProperties": false,
    ]

    /// Shopping list names in another language (mostly English) in Czech ("Heavy cream" → "Smetana ke šlehání").
    static func translate(_ names: [String], key: String) async throws -> [Translation] {
        struct Payload: Decodable { let items: [Translation] }
        let payload: Payload = try await ask(
            system: """
                You translate grocery names from a recipe app's shopping list into Czech, as a Czech family \
                would write them on a shopping list: basic form, capital first letter, no amounts \
                ("heavy cream" → "Smetana ke šlehání", "scallions" → "Jarní cibulka"). \
                A Czech name is only put into that basic form ("sekaných rajčat v plechovce" → "Rajčata v plechovce", \
                "soli" → "Sůl"). Return every name given, with "original" unchanged.
                """,
            user: "Names:\n" + names.joined(separator: "\n"), schema: translationSchema, key: key)
        return payload.items
    }

    // MARK: Whole shopping list from another app (Cookidoo)

    struct ImportItem: Decodable, Equatable {
        let name: String
        let note: String
        let aisle: String
        let emoji: String
    }

    private static var importSchema: [String: Any] {
        [
            "type": "object",
            "properties": [
                "items": [
                    "type": "array",
                    "items": [
                        "type": "object",
                        "properties": [
                            "name": ["type": "string"], "note": ["type": "string"],
                            "aisle": ["type": "string", "enum": GroceryCategory.allCases.map(\.rawValue)],
                            "emoji": ["type": "string"],
                        ],
                        "required": ["name", "note", "aisle", "emoji"],
                        "additionalProperties": false,
                    ],
                ],
            ],
            "required": ["items"],
            "additionalProperties": false,
        ]
    }

    /// Reads a whole shopping list exported from a recipe app (Cookidoo/Thermomix, often with aisle
    /// headings in capitals) into clean Czech shopping list items.
    static func readList(_ text: String, own: [String], key: String) async throws -> [ImportItem] {
        let aisles = GroceryCategory.allCases.map { "\($0.rawValue) = \($0.czech)" }.joined(separator: ", ")
        let ownLine = own.isEmpty ? "" : "\nThe family's usual item names (use exactly these for the same thing): \(own.joined(separator: ", "))."
        struct Payload: Decodable { let items: [ImportItem] }
        let payload: Payload = try await ask(
            system: """
                You turn a shopping list exported from a recipe app (usually Cookidoo/Thermomix, Czech or English) \
                into a clean Czech family shopping list.
                Rules:
                - Skip headings (aisle names, often in CAPITALS like "KONZERVOVANÉ VÝROBKY"), links and empty lines.
                - name: the plain thing to buy as a Czech family writes it on a shopping list, nominative, capital \
                first letter, as short as possible. Drop cooking details and adjectives that don't change what you \
                buy: "staršího pečiva" → "Pečivo", "sekaných rajčat v plechovce" → "Loupaná rajčata", \
                "mletého černého pepře" → "Pepř", "soli" → "Sůl", "hub" → "Houby", "vody" → skip water entirely.
                - Keep different products apart: "smetana na vaření" (cooking cream) is not "šlehačka" / \
                "smetana ke šlehání" (whipping cream, 30-33 %); "zakysaná smetana" is a third one.
                - English names are translated to Czech.
                - note: the amount in metric short units: "400 g", "1,5 kg", "200 ml", "1 l", "3 ks", "2 lžíce", \
                "1 lžička", "1 balení". Convert American units (cup 240 ml, oz 28 g, lb 454 g, tbsp = lžíce, \
                tsp = lžička). A plain number of things is "N ks". Leave empty when no amount is given. \
                No other words in the note.
                - The same product from several recipes is one item with the amounts added up; when units \
                differ, estimate the total in the bigger unit and write "cca" before it.
                - Basics everyone has at home in large amounts are still listed (salt, pepper, oil), except water.
                - aisle: one of \(aisles). emoji: one single emoji that best shows the product.
                """,
            user: "Exported list:\n" + text + ownLine, schema: importSchema, key: key)
        return payload.items
    }

    /// The parts of a Messages API reply that are read here.
    private struct MessagesResponse: Decodable {
        struct Block: Decodable { let type: String; let text: String? }
        let content: [Block]
        let stop_reason: String?
    }

    /// One structured request to the Messages API; the reply is decoded into `T`.
    private static func ask<T: Decodable>(system: String, user: String, schema: [String: Any], key: String) async throws -> T {
        let body: [String: Any] = [
            "model": model,
            "max_tokens": 4096,
            "system": system,
            "messages": [["role": "user", "content": user]],
            // A short, simple job: low effort keeps it quick and cheap.
            "output_config": ["effort": "low", "format": ["type": "json_schema", "schema": schema]],
            // If this model declines, the API retries on a suitable fallback model by itself.
            "fallbacks": "default",
        ]
        var request = URLRequest(url: endpoint, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue(key, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200: break
        case 401, 403: throw Failure.badKey
        case 402: throw Failure.noCredit
        case 400:
            let message = String(data: data, encoding: .utf8) ?? ""
            throw message.contains("credit") ? Failure.noCredit : Failure.http(400)
        case 429, 500...599: throw Failure.busy
        default: throw Failure.http(status)
        }

        let decoded = try JSONDecoder().decode(MessagesResponse.self, from: data)
        guard decoded.stop_reason != "refusal" else { throw Failure.refused }
        guard let text = decoded.content.first(where: { $0.type == "text" })?.text,
              let payload = try? JSONDecoder().decode(T.self, from: Data(text.utf8)) else {
            throw Failure.unreadable
        }
        return payload
    }
}

/// Settings › Funkce › Claude: paste the API key, try it out, remove it.
struct ClaudeKeySettingsView: View {
    @State private var draft = ""
    @State private var saved = ClaudeKey.masked
    @State private var testing = false
    @State private var testResult: String?

    var body: some View {
        NemoForm {
            Section {
                if let saved {
                    LabeledContent("Uložený klíč") { Text(saved).foregroundStyle(Theme.muted) }
                    Button("Vyzkoušet") { Task { await test() } }
                        .disabled(testing)
                    if testing { ProgressView() }
                    if let testResult { Text(testResult).font(.callout) }
                    Button("Smazat klíč", role: .destructive) {
                        ClaudeKey.value = nil
                        self.saved = nil
                        testResult = nil
                    }
                } else {
                    SecureField("sk-ant-…", text: $draft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Uložit klíč") {
                        ClaudeKey.value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                        draft = ""
                        saved = ClaudeKey.masked
                        Task { await test() }
                    }
                    .disabled(!draft.trimmingCharacters(in: .whitespaces).hasPrefix("sk-"))
                }
            } header: {
                Text("API klíč").foregroundStyle(Theme.muted)
            } footer: {
                Text("Klíč zůstává jen v Klíčence tohoto iPhonu. Do Claude se posílá jen nadiktovaná věta a názvy věcí, které obvykle kupujete, a to jen když diktuješ. Bez klíče nebo bez internetu diktování použije vlastní pravidla.").foregroundStyle(Theme.muted)
            }
            NemoSection("Jak získat klíč") {
                Text("1. Otevři console.anthropic.com a přihlas se (nebo založ účet).")
                Text("2. V Settings › Billing dobij kredit, stačí pár dolarů na dlouho.")
                Text("3. V API Keys klepni na Create Key, zkopíruj ho a vlož sem.")
                Link("Otevřít console.anthropic.com", destination: URL(string: "https://console.anthropic.com/settings/keys")!)
            }
            .font(.callout)
        }
        .navigationTitle("Claude (AI v cloudu)")
    }

    private func test() async {
        guard let key = ClaudeKey.value else { return }
        testing = true
        defer { testing = false }
        do {
            let items = try await ClaudeShoppingClient.parse("chci koupit tuňáka, rýži a dvě mléka", own: [], key: key)
            testResult = "✅ Funguje: " + items.map { $0.note.isEmpty ? $0.name : "\($0.name) (\($0.note))" }.joined(separator: ", ")
        } catch {
            testResult = "⚠️ " + ((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
        }
    }
}
