import SwiftUI

/// A habit's icon: an emoji, or an SF Symbol stored as "sf:<name>".
struct HabitIcon: View {
    let icon: String
    var color: Color = .primary
    var font: Font = .title3

    var body: some View {
        if icon.hasPrefix("sf:") {
            Image(systemName: String(icon.dropFirst(3)))
                .font(font)
                .foregroundStyle(color)
        } else {
            Text(icon).font(font)
        }
    }
}

enum Palette {
    /// 24 soft colours that work in light and dark mode.
    static let colors = [
        "#F28C38", "#F2A65A", "#E8A23A", "#F5C542", "#E5484D", "#F28DB2", "#D96BA0", "#B65FC4",
        "#8A6BD1", "#A78BDA", "#6366F1", "#3B82F6", "#5DA9E9", "#22A6C8", "#14A39A", "#2EA86B",
        "#7BC67E", "#9BBF3A", "#B5A48B", "#A0785A", "#6C8EAD", "#8D99AE", "#64748B", "#3F3F46",
    ]
}

struct ColorPickerRow: View {
    @Binding var selection: String

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 8), spacing: 10) {
            ForEach(Palette.colors, id: \.self) { c in
                Circle().fill(Color(hex: c))
                    .frame(width: 30, height: 30)
                    .overlay(Circle().stroke(.primary, lineWidth: selection == c ? 2.5 : 0).padding(-3))
                    .onTapGesture { selection = c }
                    .accessibilityAddTraits(selection == c ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(.vertical, 4)
    }
}

/// Emoji by theme, SF Symbols, or any emoji typed from the keyboard.
struct IconPicker: View {
    enum Tab: String, CaseIterable, Identifiable {
        case emoji = "Emoji"
        case symbols = "Symboly"
        var id: String { rawValue }
    }

    @Binding var selection: String
    let color: Color
    @State private var tab: Tab = .emoji
    @State private var custom = ""

    static let emojiGroups: [(String, [String])] = [
        ("Zdraví a pohyb", ["💊", "💧", "🥗", "🍎", "🥦", "🏃‍♀️", "🚶‍♀️", "🧘", "🏋️‍♀️", "🚴‍♀️", "🏊‍♀️", "🤸‍♀️", "⚽️", "🎾", "🥾", "😴", "🛌", "🦷", "🩺", "🫁", "❤️", "🧠", "🚭", "🍵"]),
        ("Péče o sebe", ["🧴", "🧼", "🪥", "💆‍♀️", "💅", "🛁", "🚿", "🧖‍♀️", "💄", "🪮", "👗", "🌸"]),
        ("Rozvoj a práce", ["📚", "📖", "✍️", "📝", "🎓", "💻", "🗂️", "📅", "🧮", "🌍", "🗣️", "🎹", "🎸", "🎨", "📷", "🧩", "♟️", "🔬"]),
        ("Domov a rodina", ["🏠", "🧹", "🧺", "🧽", "🪴", "🌱", "🐶", "🐱", "🐠", "👶", "👨‍👩‍👧", "🍳", "🛒", "💰", "📞", "✉️"]),
        ("Mysl a nálada", ["🙏", "🧘‍♀️", "😊", "🌞", "🌙", "⭐️", "✨", "🔥", "🎯", "🏆", "📵", "🌿", "☕️", "🎶", "💭", "🕯️"]),
    ]

    static let symbols = [
        "figure.walk", "figure.run", "figure.yoga", "figure.strengthtraining.traditional", "figure.pool.swim",
        "bicycle", "dumbbell", "heart.fill", "lungs.fill", "brain.head.profile", "bed.double.fill", "moon.zzz.fill",
        "drop.fill", "cup.and.saucer.fill", "fork.knife", "carrot.fill", "pills.fill", "cross.case.fill",
        "book.fill", "books.vertical.fill", "pencil", "graduationcap.fill", "laptopcomputer", "music.note",
        "guitars.fill", "paintpalette.fill", "camera.fill", "globe.europe.africa.fill", "character.book.closed.fill",
        "sun.max.fill", "moon.fill", "sparkles", "leaf.fill", "tree.fill", "flame.fill", "bolt.fill", "star.fill",
        "house.fill", "sofa.fill", "washer.fill", "basket.fill", "cart.fill", "creditcard.fill", "banknote.fill",
        "phone.fill", "envelope.fill", "calendar", "checklist", "list.bullet.clipboard.fill", "target",
        "hands.and.sparkles.fill", "face.smiling", "pawprint.fill", "dog.fill", "cat.fill", "fish.fill",
        "figure.and.child.holdinghands", "gamecontroller.fill", "tv.slash", "iphone.slash", "smoke.fill",
        "shower.fill", "bathtub.fill", "comb.fill", "mouth.fill", "eye.fill", "ear.fill", "car.fill",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Druh ikony", selection: $tab) {
                ForEach(Tab.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            switch tab {
            case .emoji:
                ForEach(Self.emojiGroups.indices, id: \.self) { g in
                    Text(Self.emojiGroups[g].0).font(.caption).foregroundStyle(Theme.muted)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8), spacing: 6) {
                        ForEach(Self.emojiGroups[g].1, id: \.self) { e in
                            Text(e).font(.title2)
                                .frame(width: 38, height: 38)
                                .background(selection == e ? color.opacity(0.25) : .clear, in: Circle())
                                .onTapGesture { selection = e }
                                .accessibilityAddTraits(.isButton)
                        }
                    }
                }
                HStack {
                    Text("Jiné emoji:")
                    TextField("napiš z klávesnice 😀", text: $custom, prompt: Theme.hint("napiš z klávesnice 😀"))
                        .onChange(of: custom) { _, value in
                            if let last = value.last, let scalar = last.unicodeScalars.first,
                               scalar.properties.isEmojiPresentation || (scalar.properties.isEmoji && scalar.value > 0x238C) {
                                selection = String(last)
                            }
                        }
                }
                .font(.subheadline)
            case .symbols:
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
                    ForEach(Self.symbols, id: \.self) { name in
                        Image(systemName: name)
                            .font(.title3)
                            .foregroundStyle(color)
                            .frame(width: 40, height: 40)
                            .background(selection == "sf:" + name ? color.opacity(0.22) : Theme.subtle.opacity(0.5),
                                        in: RoundedRectangle(cornerRadius: 10))
                            .onTapGesture { selection = "sf:" + name }
                            .accessibilityLabel(name)
                            .accessibilityAddTraits(.isButton)
                    }
                }
            }
        }
        .onAppear { if selection.hasPrefix("sf:") { tab = .symbols } }
    }
}
