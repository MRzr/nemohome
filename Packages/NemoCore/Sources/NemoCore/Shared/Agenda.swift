import Foundation

/// One line of a day's list, shared by the Today tab and the widgets.
public struct AgendaItem: Identifiable, Hashable, Sendable {
    public enum Kind: String, CaseIterable, Codable, Sendable {
        case habit, home, personal
    }

    public enum Ref: Hashable, Sendable {
        case habit(UUID)
        case occurrence(UUID)
    }

    public var id: String
    public var kind: Kind
    public var ref: Ref
    public var title: String
    /// Emoji or "sf:<symbol>": the habit's icon, or the room's for household tasks.
    public var icon: String?
    public var colorHex: String?
    public var isDone: Bool
    public var isOverdue: Bool
    /// Minutes since midnight used for "together" sorting.
    public var timeKey: Int
    /// For habits done morning and evening: "1/2".
    public var progress: String?
}

public enum AgendaSort: String, CaseIterable, Codable, Sendable {
    case together, alphabet, category
}

public enum Agenda {
    /// Items for `day`. Today also gets overdue tasks and reminders without a date.
    /// `member` limits it to one person: tasks assigned to them or to anyone, their own
    /// reminders, and habits only when the person is the phone's owner.
    public static func items(planner: Planner, day: LocalDate, today: LocalDate,
                             member: UUID? = nil, currentUser: UUID? = nil, rooms: [Room] = [],
                             kinds: Set<AgendaItem.Kind> = Set(AgendaItem.Kind.allCases)) -> [AgendaItem] {
        var result: [AgendaItem] = []

        if kinds.contains(.habit) && (member == nil || member == currentUser) && day <= today {
            for habit in planner.habits where !habit.isArchived {
                let status = HabitStats.status(of: habit, on: day, today: today, completions: planner.habitCompletions)
                guard status != .notScheduled && status != .paused else { continue }
                let done = Set(planner.habitCompletions
                    .filter { $0.habitID == habit.id && $0.date == day && $0.status == .done }.map(\.slot)).count
                result.append(AgendaItem(
                    id: "h-\(habit.id)", kind: .habit, ref: .habit(habit.id), title: habit.name,
                    icon: habit.emoji, colorHex: habit.colorHex,
                    isDone: status == .done || status == .skipped, isOverdue: false,
                    timeKey: habit.timing == .evening ? 20 * 60 : 6 * 60,
                    progress: habit.timesPerDay > 1 ? "\(done)/\(habit.timesPerDay)" : nil))
            }
        }

        var occurrences = planner.openOccurrences(on: day) + planner.closedOccurrences(on: day)
        if day == today {
            occurrences += planner.overdueOccurrences(today: today) + planner.undatedOccurrences
        }
        var seen = Set<UUID>()
        for occ in occurrences where seen.insert(occ.id).inserted {
            guard let task = planner.task(occ.taskID), !task.isDeleted else { continue }
            let kind: AgendaItem.Kind = task.kind == .home ? .home : .personal
            guard kinds.contains(kind) else { continue }
            if let member {
                if task.kind == .home || task.isShared {
                    guard task.assigneeIDs.isEmpty || task.isAssigned(to: member) else { continue }
                } else {
                    guard task.createdBy == nil || task.createdBy == member else { continue }
                }
            }
            let overdue = occ.isOverdue(today: today)
            var key = 12 * 60
            if overdue { key = -1 }
            else if let t = occ.overrideTime ?? task.dueTime { key = t.hour * 60 + t.minute }
            else if occ.isUndated { key = 13 * 60 }
            let room = task.kind == .home ? rooms.first { $0.id == task.roomID } : nil
            result.append(AgendaItem(
                id: "t-\(occ.id)", kind: kind, ref: .occurrence(occ.id),
                title: occ.overrideTitle ?? task.title,
                icon: room.map { "sf:\($0.symbolName)" }, colorHex: room?.colorHex,
                isDone: !occ.isOpen, isOverdue: overdue, timeKey: key, progress: nil))
        }
        return result
    }

    /// Open items first; then by time ("together" / "category") or by name.
    /// For "category" the result is ordered by `categoryOrder` first.
    public static func sorted(_ items: [AgendaItem], by sort: AgendaSort,
                              categoryOrder: [AgendaItem.Kind] = [.habit, .home, .personal]) -> [AgendaItem] {
        items.sorted { a, b in
            if sort == .category, a.kind != b.kind {
                return (categoryOrder.firstIndex(of: a.kind) ?? 0) < (categoryOrder.firstIndex(of: b.kind) ?? 0)
            }
            if a.isDone != b.isDone { return !a.isDone }
            if sort != .alphabet, a.timeKey != b.timeKey { return a.timeKey < b.timeKey }
            return a.title.localizedStandardCompare(b.title) == .orderedAscending
        }
    }
}
