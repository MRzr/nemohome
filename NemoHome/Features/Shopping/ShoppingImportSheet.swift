import SwiftUI
import NemoCore

/// A shopping list from Cookidoo (or any other app) as text: shared to NEMO through the share
/// sheet, or pasted here. Shows what NEMO understood, lets you untick things you already have,
/// then adds them to the list (each with its aisle and icon guessed).
struct ShoppingImportSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var skipped: Set<String> = []
    @State private var showsText = false
    /// AI translations of names that look foreign (English from Cookidoo).
    @State private var translations: [String: String] = [:]
    @State private var translating = false
    /// The whole list as read by Claude (nil = not asked or it failed; then the rules are used).
    @State private var aiLines: [ShoppingImport.Line]?
    @State private var aiSource = ""
    @State private var problem: String?

    init(initialText: String) {
        _text = State(initialValue: initialText)
    }

    private var parsed: [ShoppingImport.Line] { ShoppingImport.parse(text, known: store.shopping) }
    private var lines: [ShoppingImport.Line] {
        if let aiLines, aiSource == text { return aiLines }
        var result: [ShoppingImport.Line] = []
        for line in parsed {
            let name = translations[line.name].map { GroceryCatalog.baseName($0, known: store.shopping) ?? $0 } ?? line.name
            if let i = result.firstIndex(where: { ShoppingItem.key($0.name) == ShoppingItem.key(name) }) {
                result[i].note = ShoppingQuantity.sum(result[i].note, line.note)
            } else {
                result.append(ShoppingImport.Line(name: name, note: line.note))
            }
        }
        return result
    }
    /// Names the catalogue doesn't know: maybe English, or Czech in the wrong case ("Sekaných rajčat").
    private var foreignNames: [String] {
        parsed.map(\.name).filter { name in
            GroceryCatalog.isUnknown(name)
                && !store.shopping.contains { $0.key == ShoppingItem.key(name) }
        }
    }
    private var chosen: [ShoppingImport.Line] { lines.filter { !skipped.contains($0.name) } }

    var body: some View {
        NavigationStack {
            NemoList {
                if text.isEmpty || showsText {
                    Section {
                        PasteButton(payloadType: String.self) { strings in
                            guard let pasted = strings.first else { return }
                            Task { @MainActor in
                                text = pasted
                                skipped = []
                                showsText = false
                            }
                        }
                        .labelStyle(.titleAndIcon)
                        TextField("Nebo sem seznam napiš / vlož", text: $text, prompt: Theme.hint("Nebo sem seznam napiš / vlož"), axis: .vertical)
                            .lineLimit(4...12)
                    } footer: {
                        Text("V Cookidoo otevři Nákupní seznam › Sdílet a vyber NEMO home, nebo seznam zkopíruj a vlož ho sem.").foregroundStyle(Theme.muted)
                    }
                }
                if !lines.isEmpty {
                    Section {
                        ForEach(lines, id: \.name) { line in
                            let catalogue = GroceryCatalog.guess(line.name)
                            let guess = (emoji: line.emoji ?? catalogue.emoji, category: line.category ?? catalogue.category)
                            let on = !skipped.contains(line.name)
                            Button {
                                if on { skipped.insert(line.name) } else { skipped.remove(line.name) }
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(on ? Theme.brand : Theme.muted)
                                    Text(guess.emoji).font(.title3)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(line.name).foregroundStyle(.primary)
                                        if !line.note.isEmpty {
                                            Text(line.note).font(.caption).foregroundStyle(Theme.muted)
                                        }
                                    }
                                    Spacer()
                                    Text(guess.category.czech).font(.caption2).foregroundStyle(Theme.muted)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        HStack {
                            Text("Co přidám (\(chosen.count))").foregroundStyle(Theme.muted)
                            if translating {
                                Spacer()
                                ProgressView().controlSize(.mini)
                                Text("Nemo čte seznam…").foregroundStyle(Theme.muted)
                            }
                        }
                    } footer: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Klepnutím odškrtni, co doma máš.").foregroundStyle(Theme.muted)
                            if let problem {
                                Text("Claude teď nepomohl (\(problem)), seznam je podle vlastních pravidel.")
                            } else if !ShoppingAIParser.isAvailable {
                                Text("Spolehlivěji čte seznam Claude: přidej klíč v Nastavení › Funkce.")
                            }
                        }
                    }
                    if !showsText {
                        Button("Zobrazit původní text") { showsText = true }
                            .font(.footnote)
                    }
                } else if !text.isEmpty {
                    Section {
                        Text("V textu jsem nenašel žádné položky.").foregroundStyle(Theme.muted)
                    }
                }
            }
            .task(id: text) {
                // Claude reads the whole list when a key is saved; the rules stay as the fallback.
                let source = text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !source.isEmpty, AppFeature.cloudDictation.isOn, let key = ClaudeKey.value else { return }
                try? await Task.sleep(for: .milliseconds(600))   // typing: wait for a pause
                guard !Task.isCancelled else { return }
                translating = true
                defer { translating = false }
                let own = store.shopping.sorted { $0.timesBought > $1.timesBought }.prefix(60).map(\.name)
                do {
                    let items = try await ClaudeShoppingClient.readList(source, own: Array(own), key: key)
                    guard !Task.isCancelled else { return }
                    var result: [ShoppingImport.Line] = []
                    for item in items {
                        let name = item.name.trimmingCharacters(in: .whitespaces)
                        guard !name.isEmpty else { continue }
                        // Same thing under the household's own name.
                        let ownName = store.shopping.first { $0.key == ShoppingItem.key(name) }?.name ?? name
                        if let i = result.firstIndex(where: { ShoppingItem.key($0.name) == ShoppingItem.key(ownName) }) {
                            result[i].note = ShoppingQuantity.sum(result[i].note, item.note)
                        } else {
                            result.append(ShoppingImport.Line(name: ownName, note: item.note,
                                                              emoji: ShoppingAIParser.oneEmoji(item.emoji),
                                                              category: GroceryCategory(rawValue: item.aisle)))
                        }
                    }
                    aiLines = result
                    aiSource = text
                    problem = nil
                } catch {
                    problem = (error as? LocalizedError)?.errorDescription
                }
            }
            .task(id: foreignNames) {
                // Without Claude: Apple Intelligence may still fix single unknown names.
                let names = foreignNames.filter { translations[$0] == nil }
                guard !names.isEmpty, aiLines == nil, ShoppingAIParser.engine == .apple else { return }
                translating = true
                let found = await ShoppingAIParser.translate(names)
                translating = false
                translations.merge(found) { _, new in new }
            }
            .navigationTitle("Vložit seznam")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Přidat \(chosen.count)") {
                        store.importToShopping(chosen)
                        store.toast = AppStore.Toast(message: "🛒 Přidáno do nákupu: \(chosen.count)", canUndo: false)
                        dismiss()
                    }
                    .disabled(chosen.isEmpty)
                }
            }
        }
    }
}
