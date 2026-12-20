import SwiftUI
import NemoCore

/// The shared shopping list: big tiles by aisle (tap = bought), "Naposledy nakupované" below
/// (tap = back on the list), then every aisle of the catalogue to pick from. A "Potřebuji…" field
/// with suggestions adds anything else. The whole household sees the same list.
struct ShoppingView: View {
    @Environment(AppStore.self) private var store
    @State private var text = ""
    @State private var editing: ShoppingItem?
    /// Only one aisle of the catalogue is open at a time.
    @State private var openAisle: GroceryCategory?
    @State private var showingCards = false
    @AppStorage(AppFeature.loyaltyCards.key) private var cardsOn = true
    @AppStorage(AppFeature.listImport.key) private var importOn = true
    @State private var importing = false
    @State private var dictating = false
    @State private var creating: ShoppingItem?
    @State private var editingCatalog: ShoppingItem?
    @AppStorage("shoppingRecentOpen") private var recentOpen = true
    @State private var noting: ShoppingItem?
    @State private var noteText = ""
    @State private var isWide = false
    @FocusState private var typing: Bool

    private let columns = [GridItem(.adaptive(minimum: 92, maximum: 130), spacing: 10)]

    var body: some View {
        let aisles = ShoppingList.aisles(store.shopping)
        let recent = ShoppingList.recent(store.shopping)
        NavigationStack {
            Group {
                if isWide {
                    // Landscape: the list on the left, recent and the catalogue on the right.
                    HStack(alignment: .top, spacing: 24) {
                        ScrollView { VStack(spacing: 18) { addField; listSection(aisles); cartSection }.padding().padding(.bottom, 80) }
                        ScrollView { VStack(spacing: 18) { recentSection(recent); catalogueSection }.padding().padding(.bottom, 80) }
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 18) {
                            addField
                            listSection(aisles)
                            cartSection
                            recentSection(recent)
                            catalogueSection
                        }
                        .padding()
                        .padding(.bottom, 90)
                    }
                }
            }
            .tracksWideLayout($isWide)
            .scrollDismissesKeyboard(.interactively)
            .background(SeaBackground())
            .navigationTitle("Nákup")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if cardsOn {
                        Button { showingCards = true } label: {
                            Label("Karty", systemImage: "wallet.pass.fill").labelStyle(.titleAndIcon)
                        }
                        .accessibilityLabel("Věrnostní karty")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if importOn {
                        Button { importing = true } label: { Image(systemName: "square.and.arrow.down") }
                            .accessibilityLabel("Vložit nákupní seznam z jiné aplikace")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: ShoppingList.text(store.shopping)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Poslat nákupní seznam")
                }
            }
            .fullScreenCover(isPresented: $showingCards) { LoyaltyCardsSheet() }
            .sheet(item: $editing) { ShoppingItemEditor(item: $0) }
            .sheet(item: $creating) { ShoppingItemEditor(item: $0, isNew: true) }
            .sheet(item: $editingCatalog) { ShoppingItemEditor(item: $0, fromCatalog: true) }
            .sheet(isPresented: $dictating) { ShoppingDictationSheet() }
            .sheet(isPresented: $importing) { ShoppingImportSheet(initialText: "") }
            .alert("Poznámka", isPresented: Binding(get: { noting != nil }, set: { if !$0 { noting = nil } })) {
                TextField("např. 2 ks, bez laktózy", text: $noteText)
                Button("Uložit") {
                    if let item = noting { store.setShoppingNote(noteText, for: item) }
                    noting = nil
                }
                Button("Zrušit", role: .cancel) { noting = nil }
            } message: {
                Text(noting?.name ?? "")
            }
            .sensoryFeedback(.success, trigger: store.shopping.filter { !$0.isOnList }.count)
        }
    }

    // MARK: Add

    private var addField: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "cart.badge.plus").foregroundStyle(Theme.brand)
                TextField("Potřebuji… (poznámka za čárkou)", text: $text)
                    .focused($typing)
                    .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                    .submitLabel(.done)
                    .onSubmit(add)
                if !text.isEmpty {
                    Button(action: add) {
                        Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Theme.brand)
                    }
                    .accessibilityLabel("Přidat")
                } else {
                    Button { typing = false; dictating = true } label: {
                        Image(systemName: "mic.circle.fill").font(.title2).foregroundStyle(Theme.brand)
                    }
                    .accessibilityLabel("Nadiktovat nákup")
                }
            }
            .padding(12)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            // A tap anywhere on the field opens the keyboard. Simultaneous, so the text field still
            // gets its own tap (an .onTapGesture here swallowed it and the keyboard never came).
            .simultaneousGesture(TapGesture().onEnded { if !typing { typing = true } })
            .softShadow()

            let suggestions = GroceryCatalog.suggestions(for: text, known: store.shopping)
            if !suggestions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(suggestions, id: \.self) { entry in
                            Button {
                                withAnimation { store.addToShopping(entry) }
                                text = ""
                            } label: {
                                Text("\(entry.emoji) \(entry.name)")
                                    .font(.subheadline)
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .background(Color(hex: entry.category.colorHex).opacity(0.18), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func add() {
        let name = text
        text = ""
        withAnimation { store.addToShopping(name) }
    }

    // MARK: List

    @ViewBuilder private func listSection(_ aisles: [(category: GroceryCategory, items: [ShoppingItem])]) -> some View {
        if aisles.isEmpty && !ShoppingList.cart(store.shopping).isEmpty {
            Label("Všechno nakoupeno 🎉", systemImage: "checkmark.circle.fill")
                .font(.headline)
                .foregroundStyle(Theme.brand)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        } else if aisles.isEmpty {
            VStack(spacing: 6) {
                Text("🛒").font(.system(size: 44))
                Text("Seznam je prázdný").font(.headline)
                Text("Napiš, co potřebuješ, nebo klepni na něco níž.").font(.subheadline).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
        } else {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(aisles, id: \.category) { aisle in
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(aisle.category.emoji)  \(aisle.category.czech)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(aisle.items) { item in
                                ShoppingTile(emoji: item.emoji, name: item.name, note: item.note,
                                             color: Color(hex: item.category.colorHex), isOnList: true) {
                                    withAnimation(.spring(duration: 0.35)) { store.markBought(item) }
                                    PopSound.play()
                                }
                                .contextMenu { menu(for: item, onList: true) }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Cart

    /// Bought on this trip: greyed at the bottom; tap = back on the list, "Vyčistit koupené" clears.
    @ViewBuilder private var cartSection: some View {
        let cart = ShoppingList.cart(store.shopping)
        if !cart.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    SectionHeader(title: "Koupeno", symbol: "checkmark.circle", color: .secondary)
                    Spacer()
                    Button {
                        withAnimation(.snappy) { store.clearCart() }
                    } label: {
                        Label("Vyčistit koupené", systemImage: "trash")
                            .font(.footnote.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .tint(Theme.brand)
                }
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(cart) { item in
                        ShoppingTile(emoji: item.emoji, name: item.name, note: item.note,
                                     color: Color(hex: item.category.colorHex), isOnList: false, isBought: true) {
                            withAnimation(.spring(duration: 0.35)) { store.unmarkBought(item) }
                        }
                    }
                }
            }
            .transition(.opacity)
        }
    }

    // MARK: Recent

    @ViewBuilder private func recentSection(_ recent: [ShoppingItem]) -> some View {
        if !recent.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    withAnimation(.snappy) { recentOpen.toggle() }
                } label: {
                    HStack {
                        SectionHeader(title: "Naposledy nakupované", symbol: "clock.arrow.circlepath", color: Theme.home)
                        Spacer()
                        Text(recentOpen ? "Skrýt" : "Ukázat \(recent.count)")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.down")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(recentOpen ? 0 : -90))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(recentOpen ? "Skrýt naposledy nakupované" : "Ukázat naposledy nakupované")
                if recentOpen {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(recent) { item in
                            ShoppingTile(emoji: item.emoji, name: item.name, note: "",
                                         color: Color(hex: item.category.colorHex), isOnList: false) {
                                withAnimation(.spring(duration: 0.35)) { store.putBack(item) }
                            }
                            .contextMenu { menu(for: item, onList: false) }
                        }
                    }
                }
            }
        }
    }

    // MARK: Catalogue

    private var catalogueSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Potraviny a další", symbol: "square.grid.2x2", color: Theme.brand)
            let known = Set(store.shopping.filter(\.isOnList).map(\.key))
            ForEach(GroceryCategory.allCases) { category in
                let entries = GroceryCatalog.aisle(category, known: store.shopping)
                Group {
                    DisclosureGroup(isExpanded: Binding(
                        get: { openAisle == category },
                        set: { open in
                            withAnimation(.snappy) {
                                if open { openAisle = category } else if openAisle == category { openAisle = nil }
                            }
                        })) {
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(entries, id: \.self) { entry in
                                let onList = known.contains(ShoppingItem.key(entry.name))
                                ShoppingTile(emoji: entry.emoji, name: entry.name, note: "",
                                             color: Color(hex: category.colorHex), isOnList: onList) {
                                    withAnimation(.spring(duration: 0.35)) {
                                        if onList, let item = store.shopping.first(where: { $0.key == ShoppingItem.key(entry.name) }) {
                                            store.markBought(item)
                                        } else {
                                            store.addToShopping(entry)
                                        }
                                    }
                                }
                                .contextMenu {
                                    if let item = store.shopping.first(where: { $0.key == ShoppingItem.key(entry.name) }) {
                                        menu(for: item, onList: onList)
                                    } else {
                                        Button {
                                            editingCatalog = ShoppingItem(name: entry.name, emoji: entry.emoji,
                                                                          category: entry.category, isOnList: false,
                                                                          catalogName: entry.name)
                                        } label: { Label("Upravit", systemImage: "pencil") }
                                        Button(role: .destructive) {
                                            withAnimation { store.hideFromCatalog(entry) }
                                        } label: { Label("Smazat z nabídky", systemImage: "trash") }
                                    }
                                }
                            }
                            Button {
                                creating = ShoppingItem(name: "", emoji: category.emoji, category: category, isOnList: true)
                            } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: "plus").font(.system(size: 26, weight: .semibold))
                                    Text("Vlastní").font(.footnote.weight(.semibold))
                                }
                                .foregroundStyle(Color(hex: category.colorHex))
                                .frame(maxWidth: .infinity, minHeight: 100)
                                .background {
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .strokeBorder(Color(hex: category.colorHex).opacity(0.6),
                                                      style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Přidat vlastní položku do \(category.czech)")
                        }
                        .padding(.top, 8)
                    } label: {
                        Text("\(category.emoji)  \(category.czech)").font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                    }
                    .padding(12)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                }
            }
            let hidden = ShoppingList.hidden(store.shopping)
            if !hidden.isEmpty {
                Menu {
                    Section("Vrátit do nabídky") {
                        ForEach(hidden) { item in
                            Button("\(item.emoji) \(item.name)") { withAnimation { store.unhide(item) } }
                        }
                    }
                } label: {
                    Label("Smazané položky (\(hidden.count))", systemImage: "arrow.uturn.backward")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 4)
            }
        }
    }

    @ViewBuilder private func menu(for item: ShoppingItem, onList: Bool) -> some View {
        if onList {
            Button { noteText = item.note; noting = item } label: {
                Label(item.note.isEmpty ? "Přidat poznámku" : "Změnit poznámku", systemImage: "text.bubble")
            }
        }
        Button { editing = item } label: { Label("Upravit", systemImage: "pencil") }
        Button(role: .destructive) { withAnimation { store.deleteShoppingItem(item) } } label: {
            Label("Smazat", systemImage: "trash")
        }
    }
}

/// A big square tile: icon and name. Coloured = on the list, pale = not on it.
struct ShoppingTile: View {
    let emoji: String
    let name: String
    let note: String
    let color: Color
    let isOnList: Bool
    var isBought = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Text(emoji).font(.system(size: 34))
                Text(name)
                    .strikethrough(isBought)
                    .font(.footnote.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                if !note.isEmpty {
                    Text(note).font(.caption2).lineLimit(1).opacity(0.85)
                }
            }
            .foregroundStyle(isOnList ? .white : .primary)
            .padding(8)
            .frame(maxWidth: .infinity, minHeight: 100)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isOnList ? AnyShapeStyle(color.gradient) : AnyShapeStyle(Theme.card))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(color.opacity(isOnList ? 0 : 0.35), lineWidth: 1.5)
            }
            .softShadow()
            .opacity(isBought ? 0.55 : 1)
            .saturation(isBought ? 0.2 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isBought ? "\(name), koupeno. Klepnutím vrátíš na seznam." : isOnList ? "\(name), na seznamu. Klepnutím označíš jako koupené." : "\(name). Klepnutím přidáš na seznam.")
    }
}

/// Change the name, icon, aisle or add a note ("2 ks", "bez laktózy").
struct ShoppingItemEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var item: ShoppingItem
    var isNew = false
    /// A built-in catalogue thing the household hasn't used yet: saving makes it theirs.
    var fromCatalog = false

    private var quantityText: String {
        let parsed = ShoppingQuantity.parse(item.note)
        guard let amount = parsed.amount else { return "–" }
        return ShoppingQuantity.format(amount: amount, unit: parsed.unit, rest: "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Název") {
                    TextField("Název", text: $item.name).font(.title3)
                }
                Section("Ikonka") {
                    EmojiField(emoji: $item.emoji, color: Color(hex: item.category.colorHex))
                }
                Section("Množství a poznámka") {
                    HStack(spacing: 12) {
                        Button { item.note = ShoppingQuantity.step(item.note, by: -1) } label: {
                            Image(systemName: "minus.circle.fill").font(.title2)
                        }
                        .accessibilityLabel("Méně")
                        Text(quantityText).font(.headline.monospacedDigit()).frame(minWidth: 70)
                        Button { item.note = ShoppingQuantity.step(item.note, by: 1) } label: {
                            Image(systemName: "plus.circle.fill").font(.title2)
                        }
                        .accessibilityLabel("Více")
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.brand)
                    .frame(maxWidth: .infinity)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ShoppingQuantity.presets, id: \.self) { preset in
                                Button(preset) { item.note = ShoppingQuantity.apply(preset: preset, to: item.note) }
                                    .font(.subheadline)
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(Theme.brand.opacity(0.14), in: Capsule())
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                    TextField("např. 2×, bez laktózy", text: $item.note)
                }
                if isNew {
                    Section {
                        Toggle("Dát rovnou na seznam", isOn: $item.isOnList)
                    } footer: {
                        Text("Vlastní položka zůstane v katalogu ve své kategorii.")
                    }
                }
                Section("Kategorie") {
                    Picker("Kategorie", selection: $item.category) {
                        ForEach(GroceryCategory.allCases) { Text("\($0.emoji) \($0.czech)").tag($0) }
                    }
                    .pickerStyle(.navigationLink)
                }
            }
            .navigationTitle(isNew ? "Vlastní položka" : "Upravit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit") {
                        if isNew || fromCatalog { store.addCustomShoppingItem(item) } else { store.updateShoppingItem(item) }
                        dismiss()
                    }
                    .disabled(item.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
