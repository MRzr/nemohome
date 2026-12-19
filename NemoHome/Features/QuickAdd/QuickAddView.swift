import SwiftUI
import NemoCore

/// The + button: one line of text is enough. Date, time, repetition and room are
/// recognised from the text; "Více možností" opens the full form.
struct QuickAddView: View {
    enum Kind: String, CaseIterable, Identifiable {
        case habit = "Návyk"
        case reminder = "Úkol"
        case home = "Domácnost"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .habit: return "flame.fill"
            case .reminder: return "checklist"
            case .home: return "house.fill"
            }
        }
        var color: Color {
            switch self {
            case .habit: return Theme.habit
            case .reminder: return Theme.personal
            case .home: return Theme.home
            }
        }
    }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var defaultKind: Kind
    @State private var text = ""
    @State private var showFullForm = false
    @FocusState private var focused: Bool

    private var parsed: QuickParser.Result {
        QuickParser(roomNames: store.rooms.map(\.name)).parse(text, today: store.today)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    ForEach(Kind.allCases) { kind in
                        Button { defaultKind = kind } label: {
                            Label(kind.rawValue, systemImage: kind.symbol)
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(defaultKind == kind ? kind.color.opacity(0.18) : Theme.subtle, in: Capsule())
                                .foregroundStyle(defaultKind == kind ? kind.color : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                TextField(placeholder, text: $text, axis: .vertical)
                    .font(.title3)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit(save)
                    .padding(14)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))

                if !text.isEmpty { recognised }

                Button { showFullForm = true } label: {
                    Label("Více možností", systemImage: "slider.horizontal.3")
                }
                Spacer()
            }
            .padding()
            .background(Theme.background)
            .navigationTitle("Přidat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Přidat", action: save).disabled(parsed.title.isEmpty)
                }
            }
            .onAppear { focused = true }
            .sheet(isPresented: $showFullForm, onDismiss: { dismiss() }) {
                fullForm
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var placeholder: String {
        switch defaultKind {
        case .habit: return "Např. Čtení 20 minut každý den"
        case .reminder: return "Např. Koupit dárek zítra 18:00"
        case .home: return "Např. Vyčistit troubu každé 2 měsíce kuchyně"
        }
    }

    /// Shows what was understood, so the user can trust the one-line input.
    private var recognised: some View {
        let p = parsed
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                Chip(text: p.title.isEmpty ? "Bez názvu" : p.title, symbol: "text.cursor")
                if let d = p.date { Chip(text: CzechFormat.relative(d, today: store.today), symbol: "calendar", color: Theme.personal) }
                if let t = p.time { Chip(text: t.formatted, symbol: "clock", color: Theme.personal) }
                if let r = p.rule { Chip(text: r.czechDescription, symbol: "repeat", color: Theme.habit) }
                if let room = p.roomName { Chip(text: room, symbol: "house", color: Theme.home) }
                if p.priority == .high { Chip(text: "Vysoká priorita", color: Theme.overdue) }
            }
        }
    }

    @ViewBuilder private var fullForm: some View {
        switch defaultKind {
        case .habit:
            HabitFormView(existing: nil, prefillName: parsed.title, prefillRule: parsed.rule)
        case .reminder:
            TaskFormView(mode: .new(.reminder, date: parsed.date, title: parsed.title))
        case .home:
            TaskFormView(mode: .new(.home, roomID: store.rooms.first { $0.name == parsed.roomName }?.id,
                                    date: parsed.date, title: parsed.title))
        }
    }

    private func save() {
        let p = parsed
        guard !p.title.isEmpty else { return }
        switch defaultKind {
        case .habit:
            let rule = p.rule ?? .everyDay(from: p.date ?? store.today)
            store.addHabit(Habit(name: p.title, emoji: "⭐️", colorHex: "#8A6BD1", recurrence: rule,
                                 reminderTimes: p.time.map { [$0] } ?? []))
        case .reminder, .home:
            let kind: TaskItem.Kind = defaultKind == .home ? .home : .reminder
            var rule = p.rule
            // Household chores repeat by default (weekly from the chosen day).
            if kind == .home && rule == nil {
                let start = p.date ?? store.today
                rule = .weekly(on: [start.weekday], from: start)
            }
            if var r = rule, let date = p.date { r.startDate = date; rule = r }
            let task = TaskItem(kind: kind, title: p.title, priority: p.priority ?? .none,
                                roomID: kind == .home ? store.rooms.first { $0.name == p.roomName }?.id : nil,
                                dueTime: p.time, reminderOffsets: p.time == nil ? [] : [0],
                                recurrence: rule, isShared: kind == .home)
            store.addTask(task, date: p.date ?? store.today)
        }
        dismiss()
    }
}

struct HabitFormView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let existing: Habit?
    var prefillName = ""
    var prefillRule: RecurrenceRule? = nil

    @State private var name = ""
    @State private var details = ""
    @State private var emoji = "⭐️"
    @State private var colorHex = "#8A6BD1"
    @State private var categoryID: UUID?
    @State private var goal = ""
    @State private var timesPerDay = 1
    @State private var reminders: [Date] = []
    @State private var recurrence = RecurrenceDraft(rule: nil, defaultStart: .today())
    @State private var loaded = false

    static let emojis = ["⭐️", "📚", "🧘", "🏃‍♀️", "💊", "🧴", "💧", "🥗", "😴", "✍️", "🎹", "🧹", "🗂️", "🌱", "🙏", "📵"]
    static let colors = ["#8A6BD1", "#F28C38", "#14A39A", "#3B82F6", "#F28DB2", "#7BC67E", "#E5484D", "#6C8EAD"]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Název, např. Čtení 20 minut", text: $name).font(.title3)
                    TextField("Popis", text: $details, axis: .vertical)
                    TextField("Cíl (volitelný), např. 20 minut", text: $goal)
                }
                Section("Ikona a barva") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(Self.emojis, id: \.self) { e in
                                Text(e).font(.title2)
                                    .frame(width: 40, height: 40)
                                    .background(emoji == e ? Color(hex: colorHex).opacity(0.25) : .clear, in: Circle())
                                    .onTapGesture { emoji = e }
                                    .accessibilityAddTraits(.isButton)
                            }
                        }
                    }
                    HStack {
                        ForEach(Self.colors, id: \.self) { c in
                            Circle().fill(Color(hex: c))
                                .frame(width: 28, height: 28)
                                .overlay(Circle().stroke(.primary, lineWidth: colorHex == c ? 2 : 0))
                                .onTapGesture { colorHex = c }
                                .accessibilityAddTraits(.isButton)
                        }
                    }
                    Picker("Kategorie", selection: $categoryID) {
                        Text("Žádná").tag(UUID?.none)
                        ForEach(store.categories.filter { $0.scope == .habit }) { Text($0.name).tag(UUID?.some($0.id)) }
                    }
                }
                Section("Frekvence") {
                    RecurrenceSection(draft: $recurrence, showAnchor: false)
                    Stepper("Kolikrát za den: \(timesPerDay)", value: $timesPerDay, in: 1...2)
                }
                Section {
                    ForEach(reminders.indices, id: \.self) { i in
                        DatePicker("Připomenout", selection: $reminders[i], displayedComponents: .hourAndMinute)
                    }
                    .onDelete { reminders.remove(atOffsets: $0) }
                    Button { reminders.append(store.today.at(hour: 20, minute: 0)) } label: {
                        Label("Přidat čas připomenutí", systemImage: "bell")
                    }
                } header: {
                    Text("Připomenutí")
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
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let h = existing {
            name = h.name; details = h.details; emoji = h.emoji; colorHex = h.colorHex
            categoryID = h.categoryID; goal = h.goal; timesPerDay = h.timesPerDay
            reminders = h.reminderTimes.map { store.today.at(hour: $0.hour, minute: $0.minute) }
            recurrence = RecurrenceDraft(rule: h.recurrence, defaultStart: h.recurrence.startDate)
        } else {
            name = prefillName
            recurrence = RecurrenceDraft(rule: prefillRule ?? .everyDay(from: store.today), defaultStart: store.today)
        }
    }

    private func save() {
        let times = reminders.map { d -> TimeOfDay in
            let c = Calendar.current.dateComponents([.hour, .minute], from: d)
            return TimeOfDay(c.hour ?? 20, c.minute ?? 0)
        }.sorted()
        var habit = existing ?? Habit(name: "", emoji: emoji, colorHex: colorHex, recurrence: recurrence.rule)
        habit.name = name.trimmingCharacters(in: .whitespaces)
        habit.details = details
        habit.emoji = emoji
        habit.colorHex = colorHex
        habit.categoryID = categoryID
        habit.goal = goal
        habit.timesPerDay = timesPerDay
        habit.reminderTimes = times
        habit.recurrence = recurrence.rule
        if existing == nil { store.addHabit(habit) } else { store.updateHabit(habit) }
        dismiss()
    }
}
