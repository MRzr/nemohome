import SwiftUI
import NemoCore

/// The calendar on Today: one low row with the seven days of the week, so the day's list starts sooner.
/// The arrow at its end opens the rest (other weeks, the whole month). Tapping a day selects it;
/// open tasks can be dragged from the list onto a day to move them.
struct CalendarPicker: View {
    enum Mode: String, CaseIterable, Identifiable {
        case week = "Týden"
        case month = "Měsíc"
        var id: String { rawValue }
    }

    @Environment(AppStore.self) private var store
    @Binding var selected: LocalDate
    @AppStorage("calendarMode") private var mode: Mode = .week
    @State private var anchor: LocalDate = .today()
    @State private var isOpen = false

    /// Closed, it is always one week.
    private var shownMode: Mode { isOpen ? mode : .week }

    var body: some View {
        let days = visibleDays
        let info = DayInfo.build(store: store, days: days)
        VStack(spacing: 10) {
            if isOpen { heading }
            HStack(spacing: 6) {
                week(days, info: info)
                if !isOpen { toggle }
            }
            if isOpen {
                HStack {
                    Picker("Zobrazení", selection: $mode.animation(.snappy)) {
                        ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 180)
                    Spacer()
                    if selected != store.today || !days.contains(store.today) { backToToday }
                    toggle
                }
            } else if !days.contains(store.today) {
                backToToday
            }
        }
        .onChange(of: selected) { _, day in
            if !visibleDays.contains(day) { anchor = day }
        }
    }

    private var heading: some View {
        HStack(spacing: 4) {
            Text(title).font(.serif(26)).foregroundStyle(Theme.text)
            Spacer()
            Button { step(-1) } label: { Image(systemName: "chevron.left").frame(width: 40, height: 40) }
                .accessibilityLabel("Předchozí")
            Button { step(1) } label: { Image(systemName: "chevron.right").frame(width: 40, height: 40) }
                .accessibilityLabel("Další")
        }
        .buttonStyle(.borderless)
    }

    private func week(_ days: [LocalDate], info: [LocalDate: DayInfo]) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                ForEach(Weekday.allCases, id: \.self) { w in
                    Text(w.shortCzech).font(.caption2).foregroundStyle(Theme.muted).frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4) {
                ForEach(days, id: \.self) { day in
                    DayCell(day: day, info: info[day] ?? DayInfo(),
                            inMonth: shownMode == .week || day.month == anchor.month,
                            isToday: day == store.today, isSelected: day == selected)
                        .onTapGesture { withAnimation(.snappy) { selected = day } }
                        .dropDestination(for: String.self) { items, _ in move(items, to: day) }
                }
            }
        }
    }

    private var backToToday: some View {
        Button("Dnes") {
            withAnimation(.snappy) {
                anchor = store.today
                selected = store.today
            }
        }
        .buttonStyle(.borderless)
        .font(.subheadline.weight(.semibold))
    }

    private var toggle: some View {
        Button {
            withAnimation(.snappy) {
                // Closing must not hide the chosen day.
                if isOpen { anchor = selected }
                isOpen.toggle()
            }
        } label: {
            Image(systemName: "chevron.down")
                .font(.footnote.weight(.bold))
                .rotationEffect(.degrees(isOpen ? 180 : 0))
                .foregroundStyle(Theme.accent)
                .frame(width: 34, height: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(isOpen ? "Zmenšit kalendář na jeden týden" : "Otevřít celý kalendář")
    }

    private var title: String {
        switch mode {
        case .month: return CzechFormat.monthYear(anchor)
        case .week:
            let start = anchor.startOfWeek
            return CzechFormat.shortDate(start) + " – " + CzechFormat.shortDate(start.adding(days: 6))
        }
    }

    private var visibleDays: [LocalDate] {
        switch shownMode {
        case .week:
            return anchor.startOfWeek.through(anchor.startOfWeek.adding(days: 6))
        case .month:
            let first = anchor.startOfMonth.startOfWeek
            let last = anchor.endOfMonth.startOfWeek.adding(days: 6)
            return first.through(last)
        }
    }

    private func step(_ direction: Int) {
        withAnimation(.snappy) {
            anchor = mode == .month ? anchor.adding(months: direction, clampDay: 1) : anchor.adding(days: 7 * direction)
            selected = mode == .week ? selected.adding(days: 7 * direction) : anchor.startOfMonth
        }
    }

    private func move(_ items: [String], to day: LocalDate) -> Bool {
        var moved = false
        // Only forward: something put on a past day would jump straight back to today.
        guard day >= store.today else { return false }
        for item in items {
            guard let id = UUID(uuidString: item), let occ = store.planner.occurrence(id), occ.isOpen else { continue }
            store.postpone(occ, to: day)
            moved = true
        }
        if moved { selected = day }
        return moved
    }
}

/// What a calendar day holds, computed once per visible range.
struct DayInfo {
    var habitsScheduled = 0
    var habitsDone = 0
    var personal = 0
    var home = 0
    var done = 0
    var skipped = 0
    var postponedAway = 0

    @MainActor
    static func build(store: AppStore, days: [LocalDate]) -> [LocalDate: DayInfo] {
        guard let first = days.first, let last = days.last else { return [:] }
        var map: [LocalDate: DayInfo] = [:]
        for occ in store.planner.liveOccurrences where !(occ.isOpen && occ.isUndated) {
            let kind = store.task(for: occ)?.kind
            // Where the day's list shows it: undone tasks count on today, not on their past day.
            let shown = occ.shownDay(today: store.today)
            if shown >= first && shown <= last {
                var i = map[shown, default: DayInfo()]
                switch occ.status {
                case .done: i.done += 1
                case .skipped: i.skipped += 1
                case .scheduled:
                    if kind == .home { i.home += 1 } else { i.personal += 1 }
                }
                map[shown] = i
            }
            if occ.wasPostponed && occ.scheduledDate != occ.effectiveDate && occ.scheduledDate >= first && occ.scheduledDate <= last {
                map[occ.scheduledDate, default: DayInfo()].postponedAway += 1
            }
        }
        // Future dates of recurring tasks, projected from their rules (not stored).
        for task in store.planner.activeTasks where task.isRecurring {
            for date in store.planner.projectedDates(of: task.id, through: last) where date >= first {
                if task.kind == .home { map[date, default: DayInfo()].home += 1 } else { map[date, default: DayInfo()].personal += 1 }
            }
        }
        for day in days where day <= store.today {
            for (habit, checkDay) in store.habits(on: day) {
                map[day, default: DayInfo()].habitsScheduled += 1
                if store.habitStatus(habit, on: checkDay) == .done { map[day, default: DayInfo()].habitsDone += 1 }
            }
        }
        for day in days where day > store.today {
            let count = store.activeHabits.filter { !$0.recurrence.isQuota && !$0.isPausedNow
                && RecurrenceEngine.isScheduled(day, rule: $0.recurrence) }.count
            map[day, default: DayInfo()].habitsScheduled += count
        }
        return map
    }
}

struct DayCell: View {
    let day: LocalDate
    let info: DayInfo
    let inMonth: Bool
    let isToday: Bool
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 4) {
            Text("\(day.day)")
                .font(.callout.weight(isToday ? .bold : .regular).monospacedDigit())
                .foregroundStyle(isSelected ? Theme.ink : isToday ? Theme.accent : inMonth ? Theme.text : Theme.muted)
                .frame(maxWidth: 40, minHeight: 40)
                .glass(isSelected ? Theme.peach : Theme.inset, in: RoundedRectangle(cornerRadius: 14, style: .continuous),
                       solid: 1, lift: isSelected)
            HStack(spacing: 2) {
                if info.habitsScheduled > 0 { dot(Theme.habit.opacity(info.habitsDone == info.habitsScheduled ? 1 : 0.4)) }
                if info.personal > 0 { dot(Theme.personal) }
                if info.home > 0 { dot(Theme.home) }
                if info.postponedAway > 0 { dot(Theme.postponed) }
            }
            .opacity(inMonth ? 1 : 0.45)
            .frame(height: 5)
        }
        .frame(maxWidth: .infinity, minHeight: 46)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private func dot(_ color: Color) -> some View {
        Circle().fill(color).frame(width: 5, height: 5)
    }

    private var accessibilityText: String {
        var parts = [CzechFormat.shortDate(day)]
        if info.personal + info.home > 0 { parts.append("\(info.personal + info.home) úkolů") }
        if info.done > 0 { parts.append("\(info.done) splněno") }
        return parts.joined(separator: ", ")
    }
}

