import SwiftUI
import NemoCore

// MARK: - Split into quarters or months

/// "12 knih" as 3 per quarter: each part with what's done in it, recalculated after a delay.
struct GoalSplitCard: View {
    let goal: Goal
    let split: GoalSplit

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: goal.horizon == .year ? "Po čtvrtletích" : "Po měsících",
                              symbol: "chart.pie.fill", color: goal.color)
                ForEach(split.parts) { part in row(part) }
                if let note {
                    Text(note).font(.caption).foregroundStyle(Theme.muted)
                }
            }
        }
    }

    private func row(_ part: GoalSplit.Part) -> some View {
        let isCurrent = part.state == .current
        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(part.label.capitalizedFirst)
                    .font(.subheadline.weight(isCurrent ? .semibold : .regular))
                if part.state != .future && part.isMet && part.planned > 0 {
                    Image(systemName: "checkmark.circle.fill").font(.caption).foregroundStyle(goal.color.readable)
                }
                Spacer(minLength: 8)
                if part.state != .past && abs(part.planned - part.original) > 0.0001 {
                    Text(Goal.format(part.original)).font(.caption).strikethrough().foregroundStyle(Theme.muted)
                        .accessibilityLabel("původně \(Goal.format(part.original))")
                }
                Text(part.text(unit: goal.unit))
                    .font(.subheadline.weight(isCurrent ? .semibold : .regular).monospacedDigit())
            }
            .foregroundStyle(isCurrent ? Theme.text : Theme.muted)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(goal.color.opacity(0.16))
                    if part.done > 0 {
                        Capsule().fill(goal.color.gradient)
                            .frame(width: max(6, geo.size.width * min(1, part.planned > 0 ? part.done / part.planned : 1)))
                    }
                }
            }
            .frame(height: isCurrent ? 8 : 5)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private var note: String? {
        guard split.current != nil, abs(split.behind) > 0.0001 else { return nil }
        let amount = Goal.format(abs(split.behind)) + (goal.unit.isEmpty ? "" : " \(goal.unit)")
        return split.behind > 0 ? "Zpoždění (\(amount)) Nemo rozpočítal do zbytku."
                                : "Náskok (\(amount)) Nemo odečetl ze zbytku."
    }
}

// MARK: - Dates of steps

/// The step's date, or a calendar to give it one.
struct StepDateButton: View {
    @Environment(AppStore.self) private var store
    let due: LocalDate?
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if let due {
                Chip(text: CzechFormat.relative(due, today: store.today), symbol: "calendar", color: color)
            } else {
                Image(systemName: "calendar.badge.plus").foregroundStyle(Theme.muted)
            }
        }
        .frame(minWidth: 36, minHeight: 32)
        .contentShape(Rectangle())
        .buttonStyle(.borderless)
        .accessibilityLabel(due.map { "Termín \(CzechFormat.shortDate($0)), změnit" } ?? "Přidat termín")
    }
}

/// Picks a step's date within the goal's period, or takes it away.
struct StepDateSheet: View {
    @Environment(AppStore.self) private var store
    let goal: Goal
    let step: Goal.Milestone
    let onPick: (LocalDate?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()

    var body: some View {
        // A date set before the goal's period changed stays pickable.
        let first = min(goal.startsOn, step.dueOn ?? goal.startsOn)
        let last = max(goal.endsOn, step.dueOn ?? goal.endsOn)
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    DatePicker("Termín", selection: $date, in: first.startOfDay()...last.startOfDay(), displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .environment(\.locale, CzechFormat.locale)
                    if step.dueOn != nil {
                        Button("Bez termínu", role: .destructive) { onPick(nil); dismiss() }
                    }
                }
                .padding()
            }
            .navigationTitle(step.title.isEmpty ? "Termín kroku" : step.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Nastavit") { onPick(LocalDate(date: date)); dismiss() }.bold()
                }
            }
            .onAppear { date = (step.dueOn ?? min(last, max(first, store.today.adding(days: 7)))).startOfDay() }
        }
        .refreshesClock()
        .presentationDetents([.medium, .large])
    }
}

/// On Today: the nearest step of a goal, ready to tick off.
struct GoalStepsCard: View {
    @Environment(AppStore.self) private var store
    let steps: [DatedStep]
    let open: (Goal) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "flag.fill").foregroundStyle(Theme.habit)
                Text(steps.count == 1 ? "Další krok k cíli" : "Další kroky k cílům").font(.headline)
            }
            ForEach(steps) { item in
                HStack(spacing: 10) {
                    Button { withAnimation { store.completeStep(item.step.id, of: item.goal.id) } } label: {
                        Image(systemName: "circle").font(.title2).foregroundStyle(item.goal.color.readable)
                            .frame(minWidth: 32, minHeight: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Hotovo: \(item.step.title)")
                    Button { open(item.goal) } label: {
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.step.title).foregroundStyle(.primary).multilineTextAlignment(.leading)
                                Text(item.goal.title).font(.caption).foregroundStyle(Theme.muted).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            // No red and no "po termínu": just when it was meant to be.
                            Chip(text: CzechFormat.relative(item.due, today: store.today), symbol: "calendar",
                                 color: item.due < store.today ? Theme.postponed : item.goal.color)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Looking back

/// How often each answer came, as bars.
struct TagBars: View {
    let items: [GoalLookback.TagCount]
    let color: Color

    var body: some View {
        let most = items.map(\.count).max() ?? 1
        ForEach(items) { item in
            HStack(spacing: 10) {
                Text(item.tag).font(.subheadline).frame(width: 190, alignment: .leading)
                GeometryReader { geo in
                    Capsule().fill(color.gradient)
                        .frame(width: max(8, geo.size.width * CGFloat(item.count) / CGFloat(most)))
                }
                .frame(height: 10)
                Text("\(item.count)×").font(.caption.monospacedDigit()).foregroundStyle(Theme.muted)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// On Today at the start of a month (or through January for the year).
struct LookbackCard: View {
    @Environment(AppStore.self) private var store
    let lookback: GoalLookback
    let open: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "binoculars.fill").foregroundStyle(Theme.habit)
                Text(lookback.span.heading).font(.headline)
                Spacer(minLength: 0)
                Button { withAnimation { store.closeLookback(lookback.span) } } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Zavřít ohlédnutí")
            }
            Button(action: open) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        if !lookback.wins.isEmpty {
                            Text("Posun: " + Czech.list(lookback.wins.prefix(3).map(\.goal.title)))
                        }
                        if let top = lookback.obstacles.first {
                            Text("Nejčastěji bránilo: \(top.tag)")
                        }
                        Text("Co si vzít dál?").fontWeight(.semibold).foregroundStyle(Theme.text)
                    }
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

/// In Cíle: what was taken on last time, and the way to the looks back.
struct LookbackEntry: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let carried = GoalLookback.carried(store.goalReflections, today: store.today)
        let waiting = store.waitingLookback
        NavigationLink(value: waiting?.span ?? LookbackSpan(.month, containing: store.today)) {
            HStack(spacing: 12) {
                Image(systemName: "binoculars.fill").foregroundStyle(Theme.habit)
                VStack(alignment: .leading, spacing: 4) {
                    Text(waiting?.span.heading ?? "Ohlédnutí za měsícem a rokem")
                        .font(.subheadline.weight(.semibold))
                    ForEach(carried) { note in
                        Text("Beru si dál: \(note.text)").font(.caption).foregroundStyle(Theme.muted).lineLimit(3)
                    }
                    if carried.isEmpty {
                        Text("Co vyšlo, co bránilo a co si vzít dál").font(.caption).foregroundStyle(Theme.muted)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(14)
            .glass(Theme.card, in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// One month or year: what worked, what got in the way, what to take on.
struct GoalLookbackView: View {
    @Environment(AppStore.self) private var store
    @State private var span: LookbackSpan
    @State private var text = ""
    @FocusState private var writing: Bool

    init(span: LookbackSpan) { _span = State(initialValue: span) }

    var body: some View {
        let lookback = store.goalLookback(span)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Období", selection: Binding(get: { span.horizon }, set: { change($0) })) {
                    Text("Měsíc").tag(Goal.Horizon.month)
                    Text("Rok").tag(Goal.Horizon.year)
                }
                .pickerStyle(.segmented)
                stepper

                if lookback.isEmpty {
                    Card {
                        EmptyHint(text: isRunning ? "Zatím tu nic není. Plní se check-iny a hotovými kroky."
                                                  : "V tomhle období není žádný check-in ani hotový krok.", symbol: "binoculars")
                    }
                }
                if !lookback.wins.isEmpty {
                    goalsCard("Co vyšlo", symbol: "star.fill", color: Theme.done, items: lookback.wins)
                }
                if !lookback.obstacles.isEmpty {
                    tagsCard("Co nejčastěji bránilo", symbol: "tortoise.fill", color: Theme.postponed, items: lookback.obstacles)
                }
                if !lookback.helpers.isEmpty {
                    tagsCard("Co pomáhalo", symbol: "hand.thumbsup.fill", color: Theme.done, items: lookback.helpers)
                }
                if !lookback.custom.isEmpty {
                    tagsCard("Vlastní odpovědi", symbol: "text.bubble.fill", color: Theme.sea, items: lookback.custom)
                }
                if !lookback.others.isEmpty {
                    goalsCard("Co se nehnulo", symbol: "moon.zzz.fill", color: Theme.sea, items: lookback.others)
                }
                takeOn(lookback)
            }
            .padding()
            .padding(.bottom, 80)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(SeaBackground())
        .navigationTitle("Ohlédnutí")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { text = store.reflection(for: span) }
        .onDisappear { store.saveReflection(text, for: span) }
    }

    /// Moves to another month or year; what was written stays with the one it was written for.
    private func show(_ new: LookbackSpan) {
        store.saveReflection(text, for: span)
        writing = false
        span = new
        text = store.reflection(for: new)
    }

    private func change(_ horizon: Goal.Horizon) {
        guard horizon != span.horizon else { return }
        // From a past year to its December, from this year to this month.
        show(LookbackSpan(horizon, containing: min(store.today, span.range.upperBound)))
    }

    private var isRunning: Bool { span.range.contains(store.today) }

    private var stepper: some View {
        let first = store.visibleGoals.map(\.startsOn).min() ?? store.today
        return HStack {
            Button { show(span.previous) } label: { arrow("chevron.left", isOn: span.start > first) }
                .disabled(span.start <= first)
                .accessibilityLabel("Předchozí")
            Spacer()
            VStack(spacing: 0) {
                Text(span.title).font(.serif(28)).foregroundStyle(Theme.text)
                if isRunning { Text("zatím").font(.subheadline).foregroundStyle(Theme.muted) }
            }
            Spacer()
            Button { show(span.next) } label: { arrow("chevron.right", isOn: span.range.upperBound < store.today) }
                .disabled(span.range.upperBound >= store.today)
                .accessibilityLabel("Další")
        }
        .buttonStyle(.plain)
    }

    /// Quieter when there is nowhere to go, but still visible at night (the system's own grey isn't).
    private func arrow(_ symbol: String, isOn: Bool) -> some View {
        Image(systemName: symbol)
            .font(.body.weight(isOn ? .semibold : .regular))
            .foregroundStyle(isOn ? Theme.accent : Theme.muted)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    private func goalsCard(_ title: String, symbol: String, color: Color, items: [GoalLookback.Item]) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: title, symbol: symbol, color: color)
                ForEach(items) { item in
                    HStack(alignment: .top, spacing: 12) {
                        GoalIconBadge(symbol: item.goal.symbol, colorHex: item.goal.colorHex, size: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.goal.title).font(.subheadline.weight(.semibold))
                            ForEach(item.lines, id: \.self) { Text($0).font(.caption).foregroundStyle(Theme.muted) }
                        }
                    }
                }
            }
        }
    }

    private func tagsCard(_ title: String, symbol: String, color: Color, items: [GoalLookback.TagCount]) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: title, symbol: symbol, color: color)
                TagBars(items: Array(items.prefix(5)), color: color)
            }
        }
    }

    private func takeOn(_ lookback: GoalLookback) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Co si vzít dál", symbol: "arrow.turn.up.right", color: Theme.brand)
                if let tip = lookback.tip {
                    HStack(alignment: .top, spacing: 8) {
                        Text("💡")
                        Text(tip).font(.subheadline)
                    }
                }
                TextField("Třeba: číst každou neděli ráno", text: $text, prompt: Theme.hint("Třeba: číst každou neděli ráno"), axis: .vertical)
                    .lineLimit(2...6)
                    .focused($writing)
                    .padding(12)
                    .background(Theme.inset, in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
                HStack {
                    Text(span.horizon == .year ? "Uvidíš to celý příští rok nahoře v Cílech."
                                               : "Uvidíš to celý další měsíc nahoře v Cílech.")
                        .font(.caption).foregroundStyle(Theme.muted)
                    Spacer(minLength: 8)
                    if writing {
                        Button("Uložit") { store.saveReflection(text, for: span); writing = false }.bold()
                    }
                }
            }
        }
    }
}

extension View {
    /// "Hotovo" for a page that is usually pushed but now opens as a sheet.
    func closable() -> some View { modifier(Closable()) }
}

private struct Closable: ViewModifier {
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Hotovo") { dismiss() } }
        }
    }
}
