import SwiftUI
import NemoCore

/// Create or edit a habit: name, icon, colour, morning/evening and how often.
struct HabitFormView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let existing: Habit?
    var typeSwitch: Binding<NewItemKind>? = nil

    @State private var name = ""
    @State private var icon = "⭐️"
    @State private var colorHex = "#8A6BD1"
    @State private var timing: Habit.PartOfDay = .morning
    @State private var recurrence = RecurrenceDraft(rule: nil, defaultStart: .today())
    @State private var confirmDelete = false
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            NemoForm {
                if let typeSwitch { TypeSwitchSection(kind: typeSwitch) }
                Section {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().fill(Color(hex: colorHex).opacity(0.18))
                            HabitIcon(icon: icon, color: Color(hex: colorHex))
                        }
                        .frame(width: 44, height: 44)
                        TextField("Název, např. Čtení 20 minut", text: $name, prompt: Theme.hint("Název, např. Čtení 20 minut")).font(.title3)
                    }
                }
                NemoSection("Kdy") {
                    Picker("Část dne", selection: $timing) {
                        ForEach(Habit.PartOfDay.allCases, id: \.self) { Text($0.czech).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                NemoSection("Jak často") {
                    RecurrenceSection(draft: $recurrence, showAnchor: false, showDates: false)
                }
                Section {
                    EmojiField(emoji: $icon, color: Color(hex: colorHex))
                } header: {
                    Text("Ikona").foregroundStyle(Theme.muted)
                } footer: {
                    Text("Klepni a napiš libovolný emoji (na klávesnici přepni na 😀).").foregroundStyle(Theme.muted)
                }
                NemoSection("Barva") {
                    ColorPickerRow(selection: $colorHex)
                }
                if let habit = existing {
                    Section {
                        if habit.isPausedNow {
                            Button { store.resumeHabit(habit); dismiss() } label: {
                                Label("Obnovit návyk", systemImage: "play.circle")
                            }
                        } else {
                            Button { store.pauseHabit(habit); dismiss() } label: {
                                Label("Pozastavit návyk", systemImage: "pause.circle")
                            }
                        }
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Label("Smazat návyk", systemImage: "trash")
                        }
                    }
                }
            }
            .navigationTitle(existing == nil ? "Nový návyk" : "Upravit návyk")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit", action: save).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog("Smazat návyk i s jeho historií?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Smazat", role: .destructive) {
                    if let existing { store.deleteHabit(existing) }
                    dismiss()
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let h = existing {
            name = h.name
            icon = h.emoji
            colorHex = h.colorHex
            timing = h.timing
            recurrence = RecurrenceDraft(rule: h.recurrence, defaultStart: h.recurrence.startDate)
        } else {
            recurrence = RecurrenceDraft(rule: .everyDay(from: store.today), defaultStart: store.today)
        }
    }

    private func save() {
        var habit = existing ?? Habit(name: "", emoji: icon, colorHex: colorHex, recurrence: recurrence.rule)
        habit.name = name.trimmingCharacters(in: .whitespaces)
        habit.emoji = icon
        habit.colorHex = colorHex
        habit.categoryID = nil
        habit.timing = timing
        var rule = recurrence.rule
        // The start date isn't asked: a new habit starts today, an edited one keeps its start.
        rule.startDate = existing?.recurrence.startDate ?? store.today
        habit.recurrence = rule
        if existing == nil { store.addHabit(habit) } else { store.updateHabit(habit) }
        dismiss()
    }
}


/// One emoji typed straight from the keyboard instead of picking from a grid.
struct EmojiField: View {
    @Binding var emoji: String
    let color: Color
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 14) {
            HabitIcon(icon: emoji, color: color, font: .largeTitle)
                .frame(width: 56, height: 56)
                .background(color.opacity(0.15), in: Circle())
                .onTapGesture { focused = true }
            TextField("Napiš emoji, třeba 🧘", text: $text, prompt: Theme.hint("Napiš emoji, třeba 🧘"))
                .font(.title2)
                .focused($focused)
                .onChange(of: text) { _, new in
                    // Keep only the last character typed (one emoji, even a combined one like 🧘‍♀️).
                    guard let last = new.last else { return }
                    let one = String(last)
                    if one != text { text = one }
                    emoji = one
                }
        }
        .onAppear { text = emoji.hasPrefix("sf:") ? "" : emoji }
    }
}
