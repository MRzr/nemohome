import SwiftUI
import NemoCore

/// Week (default) or month calendar shown on the Today tab. Tapping a day selects it;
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

    var body: some View {
        let days = visibleDays
        let info = DayInfo.build(store: store, days: days)
        VStack(spacing: 10) {
            HStack {
                Button { step(-1) } label: { Image(systemName: "chevron.left") }
                    .accessibilityLabel("Předchozí")
                Spacer()
                Text(title).font(.subheadline.weight(.semibold))
                Spacer()
                Button { step(1) } label: { Image(systemName: "chevron.right") }
                    .accessibilityLabel("Další")
            }
            .buttonStyle(.borderless)

            HStack(spacing: 0) {
                ForEach(Weekday.allCases, id: \.self) { w in
                    Text(w.shortCzech).font(.caption2).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4) {
                ForEach(days, id: \.self) { day in
                    DayCell(day: day, info: info[day] ?? DayInfo(),
                            inMonth: mode == .week || day.month == anchor.month,
                            isToday: day == store.today, isSelected: day == selected)
                        .onTapGesture { withAnimation(.snappy) { selected = day } }
                        .dropDestination(for: String.self) { items, _ in move(items, to: day) }
                }
            }

            HStack {
                Picker("Zobrazení", selection: $mode.animation(.snappy)) {
                    ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 180)
                Spacer()
                if selected != store.today || !visibleDays.contains(store.today) {
                    Button("Dnes") {
                        withAnimation(.snappy) {
                            anchor = store.today
                            selected = store.today
                        }
                    }
                    .buttonStyle(.borderless)
                    .font(.subheadline.weight(.semibold))
                }
            }
        }
        .padding(.vertical, 4)
        .onChange(of: selected) { _, day in
            if !visibleDays.contains(day) { anchor = day }
        }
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
        switch mode {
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
    var overdue = 0

    @MainActor
    static func build(store: AppStore, days: [LocalDate]) -> [LocalDate: DayInfo] {
        guard let first = days.first, let last = days.last else { return [:] }
        var map: [LocalDate: DayInfo] = [:]
        for occ in store.planner.liveOccurrences where !(occ.isOpen && occ.isUndated) {
            let kind = store.task(for: occ)?.kind
            if occ.effectiveDate >= first && occ.effectiveDate <= last {
                var i = map[occ.effectiveDate, default: DayInfo()]
                switch occ.status {
                case .done: i.done += 1
                case .skipped: i.skipped += 1
                case .scheduled:
                    if occ.isOverdue(today: store.today) { i.overdue += 1 }
                    if kind == .home { i.home += 1 } else { i.personal += 1 }
                }
                map[occ.effectiveDate] = i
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
            for habit in store.activeHabits {
                switch store.habitStatus(habit, on: day) {
                case .done: map[day, default: DayInfo()].habitsScheduled += 1; map[day, default: DayInfo()].habitsDone += 1
                case .pending, .partial, .missed, .skipped: map[day, default: DayInfo()].habitsScheduled += 1
                default: break
                }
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
                .foregroundStyle(isSelected ? .white : isToday ? Theme.brand : inMonth ? .primary : .secondary)
                .frame(width: 32, height: 32)
                .background(isSelected ? Theme.brand : .clear, in: Circle())
            HStack(spacing: 2) {
                if info.habitsScheduled > 0 { dot(Theme.habit.opacity(info.habitsDone == info.habitsScheduled ? 1 : 0.4)) }
                if info.personal > 0 { dot(Theme.personal) }
                if info.home > 0 { dot(Theme.home) }
                if info.postponedAway > 0 { dot(Theme.postponed) }
                if info.overdue > 0 { dot(Theme.overdue) }
            }
            .frame(height: 5)
        }
        .frame(maxWidth: .infinity, minHeight: 46)
        .opacity(inMonth ? 1 : 0.45)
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
        if info.overdue > 0 { parts.append("\(info.overdue) po termínu") }
        return parts.joined(separator: ", ")
    }
}

