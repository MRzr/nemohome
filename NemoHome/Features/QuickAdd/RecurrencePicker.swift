import SwiftUI
import NemoCore

/// Editable form state for a `RecurrenceRule`.
struct RecurrenceDraft: Equatable {
    enum Kind: String, CaseIterable, Identifiable {
        case daily = "Každý den"
        case everyNDays = "Každých X dní"
        case weekly = "Vybrané dny v týdnu"
        case everyNWeeks = "Každých X týdnů"
        case monthly = "Jednou měsíčně"
        case everyNMonths = "Každých X měsíců"
        case yearly = "Jednou ročně"
        case timesPerWeek = "X× týdně"
        case timesPerMonth = "X× měsíčně"
        var id: String { rawValue }
    }

    enum MonthDayMode: String, CaseIterable, Identifiable {
        case number = "Den v měsíci"
        case last = "Poslední den"
        case weekday = "Den v týdnu"
        var id: String { rawValue }
    }

    var kind: Kind = .weekly
    var interval = 2
    var count = 3
    var weekdays: Set<Weekday> = []
    var monthDayMode: MonthDayMode = .number
    var monthDay = 1
    var ordinal = 1
    var ordinalWeekday: Weekday = .saturday
    var anchor: RecurrenceRule.Anchor = .schedule
    var preferred: Weekday?
    var start: Date
    var hasEnd = false
    var end: Date

    init(rule: RecurrenceRule?, defaultStart: LocalDate) {
        start = (rule?.startDate ?? defaultStart).startOfDay()
        end = (rule?.endDate ?? defaultStart.adding(months: 3)).startOfDay()
        weekdays = [defaultStart.weekday]
        monthDay = defaultStart.day
        guard let rule else { return }
        hasEnd = rule.endDate != nil
        anchor = rule.anchor
        preferred = rule.preferredWeekday
        switch rule.frequency {
        case .daily(let n):
            kind = n == 1 ? .daily : .everyNDays
            interval = max(2, n)
        case .weekly(let n, let days):
            kind = n == 1 ? .weekly : .everyNWeeks
            interval = max(2, n)
            weekdays = days.isEmpty ? [rule.startDate.weekday] : days
        case .monthly(let n, let day):
            kind = n == 1 ? .monthly : .everyNMonths
            interval = max(2, n)
            switch day {
            case .day(let d): monthDayMode = .number; monthDay = d
            case .last: monthDayMode = .last
            case .weekday(let o, let w): monthDayMode = .weekday; ordinal = o; ordinalWeekday = w
            }
        case .yearly:
            kind = .yearly
        case .timesPerWeek(let n):
            kind = .timesPerWeek; count = n
        case .timesPerMonth(let n):
            kind = .timesPerMonth; count = n
        }
    }

    var startDate: LocalDate { LocalDate(date: start) }

    var rule: RecurrenceRule {
        let frequency: RecurrenceRule.Frequency
        let monthDaySpec: RecurrenceRule.MonthDay = switch monthDayMode {
        case .number: .day(monthDay)
        case .last: .last
        case .weekday: .weekday(ordinal: ordinal, ordinalWeekday)
        }
        switch kind {
        case .daily: frequency = .daily(interval: 1)
        case .everyNDays: frequency = .daily(interval: interval)
        case .weekly: frequency = .weekly(interval: 1, weekdays: weekdays)
        case .everyNWeeks: frequency = .weekly(interval: interval, weekdays: weekdays)
        case .monthly: frequency = .monthly(interval: 1, day: monthDaySpec)
        case .everyNMonths: frequency = .monthly(interval: interval, day: monthDaySpec)
        case .yearly: frequency = .yearly(interval: 1, month: startDate.month, day: startDate.day)
        case .timesPerWeek: frequency = .timesPerWeek(count)
        case .timesPerMonth: frequency = .timesPerMonth(count)
        }
        return RecurrenceRule(frequency: frequency, anchor: anchor, startDate: startDate,
                              endDate: hasEnd ? LocalDate(date: end) : nil, preferredWeekday: preferred)
    }

    var usesInterval: Bool { [.everyNDays, .everyNWeeks, .everyNMonths].contains(kind) }
    var usesWeekdays: Bool { [.weekly, .everyNWeeks].contains(kind) }
    var usesMonthDay: Bool { [.monthly, .everyNMonths].contains(kind) }
    var usesCount: Bool { [.timesPerWeek, .timesPerMonth].contains(kind) }
    var usesPreferred: Bool { [.monthly, .everyNMonths, .yearly].contains(kind) || (kind == .everyNDays && interval >= 7) }
}

/// Form section for editing a recurrence. `showAnchor` is on for household chores.
struct RecurrenceSection: View {
    @Binding var draft: RecurrenceDraft
    var showAnchor = true
    /// Off for habits and household chores: they always start today and have no end.
    var showDates = true

    var body: some View {
        Picker("Opakování", selection: $draft.kind) {
            ForEach(RecurrenceDraft.Kind.allCases) { Text($0.rawValue).tag($0) }
        }

        if draft.usesInterval {
            Stepper(value: $draft.interval, in: 2...365) {
                Text(intervalText)
            }
        }
        if draft.usesCount {
            Stepper(value: $draft.count, in: 1...(draft.kind == .timesPerWeek ? 7 : 31)) {
                Text("\(draft.count)× \(draft.kind == .timesPerWeek ? "týdně" : "měsíčně")")
            }
        }
        if draft.usesWeekdays {
            WeekdayPicker(selection: $draft.weekdays)
        }
        if draft.usesMonthDay {
            Picker("Kdy v měsíci", selection: $draft.monthDayMode) {
                ForEach(RecurrenceDraft.MonthDayMode.allCases) { Text($0.rawValue).tag($0) }
            }
            switch draft.monthDayMode {
            case .number:
                Stepper(value: $draft.monthDay, in: 1...31) { Text("\(draft.monthDay). den v měsíci") }
            case .last:
                EmptyView()
            case .weekday:
                Picker("Pořadí", selection: $draft.ordinal) {
                    Text("První").tag(1)
                    Text("Druhý").tag(2)
                    Text("Třetí").tag(3)
                    Text("Čtvrtý").tag(4)
                    Text("Poslední").tag(-1)
                }
                Picker("Den", selection: $draft.ordinalWeekday) {
                    ForEach(Weekday.allCases, id: \.self) { Text($0.czech).tag($0) }
                }
            }
        }
        if draft.usesPreferred {
            Picker("Preferovaný den", selection: $draft.preferred) {
                Text("Žádný").tag(Weekday?.none)
                ForEach(Weekday.allCases, id: \.self) { Text($0.czech).tag(Weekday?.some($0)) }
            }
        }
        if showAnchor && !draft.usesCount {
            Picker("Další termín počítat", selection: $draft.anchor) {
                Text("Podle plánu").tag(RecurrenceRule.Anchor.schedule)
                Text("Od splnění").tag(RecurrenceRule.Anchor.completion)
            }
        }
        if showDates {
            DatePicker("Začátek", selection: $draft.start, displayedComponents: .date)
            Toggle("Datum ukončení", isOn: $draft.hasEnd.animation())
            if draft.hasEnd {
                DatePicker("Konec", selection: $draft.end, in: draft.start..., displayedComponents: .date)
            }
        }
        Text(draft.rule.czechDescription)
            .font(.footnote)
            .foregroundStyle(Theme.muted)
    }

    private var intervalText: String {
        let n = draft.interval
        switch draft.kind {
        case .everyNDays: return Czech.plural(n, "Každý", "Každé", "Každých") + " \(n) " + Czech.plural(n, "den", "dny", "dní")
        case .everyNWeeks: return Czech.plural(n, "Každý", "Každé", "Každých") + " \(n) " + Czech.plural(n, "týden", "týdny", "týdnů")
        default: return Czech.plural(n, "Každý", "Každé", "Každých") + " \(n) " + Czech.plural(n, "měsíc", "měsíce", "měsíců")
        }
    }
}

struct WeekdayPicker: View {
    @Binding var selection: Set<Weekday>

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Weekday.allCases, id: \.self) { day in
                let on = selection.contains(day)
                Button {
                    if on { if selection.count > 1 { selection.remove(day) } } else { selection.insert(day) }
                } label: {
                    Text(day.shortCzech)
                        .font(.subheadline.weight(on ? .semibold : .regular))
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(on ? Theme.brand.opacity(0.2) : Theme.subtle, in: RoundedRectangle(cornerRadius: 8))
                        .foregroundStyle(on ? Theme.brand.readable : Theme.text)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}
