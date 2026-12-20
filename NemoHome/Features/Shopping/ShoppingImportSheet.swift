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

    init(initialText: String) {
        _text = State(initialValue: initialText)
    }

    private var parsed: [ShoppingImport.Line] { ShoppingImport.parse(text, known: store.shopping) }
    private var lines: [ShoppingImport.Line] {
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
    /// Names left in another language: plain ASCII and unknown to the catalogue.
    private var foreignNames: [String] {
        parsed.map(\.name).filter { name in
            name.unicodeScalars.allSatisfy(\.isASCII) && GroceryCatalog.isUnknown(name)
                && !store.shopping.contains { $0.key == ShoppingItem.key(name) }
        }
    }
    private var chosen: [ShoppingImport.Line] { lines.filter { !skipped.contains($0.name) } }

    var body: some View {
        NavigationStack {
            List {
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
                        TextField("Nebo sem seznam napiš / vlož", text: $text, axis: .vertical)
                            .lineLimit(4...12)
                    } footer: {
                        Text("V Cookidoo otevři Nákupní seznam › Sdílet a vyber NEMO home, nebo seznam zkopíruj a vlož ho sem.")
                    }
                }
                if !lines.isEmpty {
                    Section {
                        ForEach(lines, id: \.name) { line in
                            let guess = GroceryCatalog.guess(line.name)
                            let on = !skipped.contains(line.name)
                            Button {
                                if on { skipped.insert(line.name) } else { skipped.remove(line.name) }
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(on ? Theme.brand : .secondary)
                                    Text(guess.emoji).font(.title3)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(line.name).foregroundStyle(.primary)
                                        if !line.note.isEmpty {
                                            Text(line.note).font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    Text(guess.category.czech).font(.caption2).foregroundStyle(.tertiary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        HStack {
                            Text("Co přidám (\(chosen.count))")
                            if translating {
                                Spacer()
                                ProgressView().controlSize(.mini)
                                Text("překládám…")
                            }
                        }
                    } footer: {
                        Text("Klepnutím odškrtni, co doma máš. Anglické názvy přeložím a americké jednotky přepočítám.")
                    }
                    if !showsText {
                        Button("Zobrazit původní text") { showsText = true }
                            .font(.footnote)
                    }
                } else if !text.isEmpty {
                    Section {
                        Text("V textu jsem nenašel žádné položky.").foregroundStyle(.secondary)
                    }
                }
            }
            .task(id: foreignNames) {
                let names = foreignNames.filter { translations[$0] == nil }
                guard !names.isEmpty, ShoppingAIParser.isAvailable else { return }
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
