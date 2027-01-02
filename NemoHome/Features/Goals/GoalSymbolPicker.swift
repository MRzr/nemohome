import SwiftUI
import NemoCore

/// "Další ikonky…" in the goal editor: many more Apple (SF Symbols) icons, by topic, with search.
struct GoalSymbolPicker: View {
    @Binding var symbol: String
    let colorHex: String
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    /// Topic, words to find it by, icons.
    static let groups: [(title: String, words: String, symbols: [String])] = [
        ("Sport a pohyb", "sport pohyb běh cvičení fitness kolo plavání chůze jóga hory", [
            "figure.run", "figure.walk", "figure.hiking", "figure.outdoor.cycle", "figure.pool.swim", "figure.yoga",
            "figure.strengthtraining.traditional", "figure.dance", "figure.skiing.downhill", "figure.climbing",
            "figure.tennis", "figure.soccer", "dumbbell.fill", "bicycle", "sportscourt.fill", "mountain.2.fill",
            "stopwatch.fill", "medal.fill", "trophy.fill", "flame.fill"]),
        ("Zdraví a klid", "zdraví klid spánek meditace jídlo voda dieta lékař psychika", [
            "heart.fill", "heart.text.square.fill", "bed.double.fill", "moon.stars.fill", "zzz", "figure.mind.and.body",
            "brain.head.profile", "lungs.fill", "drop.fill", "pills.fill", "cross.case.fill", "stethoscope",
            "fork.knife", "carrot.fill", "cup.and.saucer.fill", "wineglass", "nosign", "smoke.fill", "sun.max.fill",
            "face.smiling"]),
        ("Peníze a práce", "peníze práce spoření úspory kariéra firma investice dluh rozpočet", [
            "banknote.fill", "creditcard.fill", "dollarsign.circle.fill", "eurosign.circle.fill", "chart.line.uptrend.xyaxis",
            "chart.pie.fill", "briefcase.fill", "building.2.fill", "laptopcomputer", "desktopcomputer", "doc.text.fill",
            "calendar", "clock.fill", "envelope.fill", "phone.fill", "person.2.fill", "lightbulb.fill", "hammer.fill",
            "wrench.and.screwdriver.fill", "signature"]),
        ("Učení a koníčky", "učení škola jazyk kniha čtení hudba kreslení hobby kurz psaní", [
            "book.fill", "books.vertical.fill", "graduationcap.fill", "character.bubble.fill", "globe.europe.africa.fill",
            "pencil", "paintbrush.fill", "paintpalette.fill", "music.note", "guitars.fill", "pianokeys", "mic.fill",
            "camera.fill", "film.fill", "gamecontroller.fill", "puzzlepiece.fill", "theatermasks.fill", "scissors",
            "tshirt.fill", "camera.macro"]),
        ("Domov a rodina", "domov rodina dům byt úklid zahrada děti partner pes kočka", [
            "house.fill", "sofa.fill", "bed.double.fill", "washer.fill", "sparkles", "leaf.fill", "tree.fill",
            "camera.macro", "figure.2.and.child.holdinghands", "heart.circle.fill", "person.3.fill", "pawprint.fill",
            "dog.fill", "cat.fill", "gift.fill", "birthday.cake.fill", "shippingbox.fill", "key.fill", "lock.fill",
            "lamp.desk.fill"]),
        ("Cesty a zážitky", "cesty výlet dovolená auto letadlo vlak moře mapa zážitek", [
            "airplane", "car.fill", "tram.fill", "sailboat.fill", "map.fill", "globe", "location.fill", "tent.fill",
            "beach.umbrella.fill", "mountain.2.fill", "suitcase.fill", "ticket.fill", "camera.fill", "binoculars.fill",
            "sun.horizon.fill", "snowflake", "fish.fill", "bird.fill", "star.fill", "flag.fill"]),
        ("Návyky a digitál", "návyky telefon mobil sociální sítě digitální detox obrazovka", [
            "iphone.slash", "iphone", "bell.slash.fill", "wifi.slash", "tv.fill", "hourglass", "timer", "alarm.fill",
            "checkmark.circle.fill", "target", "scope", "arrow.triangle.2.circlepath", "repeat", "list.bullet",
            "chart.bar.fill", "bolt.fill", "battery.100percent", "leaf.arrow.triangle.circlepath", "trash.fill",
            "hand.raised.fill"]),
    ]

    private var shown: [(title: String, words: String, symbols: [String])] {
        let query = ShoppingItem.key(search)
        guard !query.isEmpty else { return Self.groups }
        return Self.groups.compactMap { group in
            if ShoppingItem.key(group.title + " " + group.words).contains(query) { return group }
            let hits = group.symbols.filter { $0.replacingOccurrences(of: ".", with: " ").contains(query) }
            return hits.isEmpty ? nil : (group.title, group.words, hits)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(shown, id: \.title) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(group.title).font(.headline)
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 12) {
                                ForEach(group.symbols, id: \.self) { name in
                                    Button {
                                        symbol = name
                                        dismiss()
                                    } label: {
                                        GoalIconBadge(symbol: name, colorHex: colorHex, size: 48)
                                            .overlay(RoundedRectangle(cornerRadius: 48 * 0.26 + 3, style: .continuous)
                                                .stroke(Color.primary, lineWidth: symbol == name ? 2.5 : 0)
                                                .padding(-3))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    if shown.isEmpty {
                        Text("Nic takového jsem nenašel.").foregroundStyle(Theme.muted)
                    }
                }
                .padding()
            }
            .searchable(text: $search, prompt: "Hledat (např. sport, peníze, cesty)")
            .navigationTitle("Ikonky")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { dismiss() } }
            }
        }
        .refreshesClock()
    }
}
