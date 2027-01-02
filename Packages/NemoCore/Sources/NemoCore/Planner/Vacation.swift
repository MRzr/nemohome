import Foundation

/// "Režim dovolená": for a few days habits are paused (no missed days, streaks keep) and the
/// household chores due meanwhile wait until the day after you're back.
public struct Vacation: Codable, Hashable, Sendable {
    public var start: LocalDate
    public var end: LocalDate
    /// Also move household chores (on by default; off when only you are away).
    public var movesHomeTasks: Bool
    /// 0.33: move only the chores that are mine alone, the others stay with whoever is at home (nil = all).
    public var onlyMine: Bool?

    public init(start: LocalDate, end: LocalDate, movesHomeTasks: Bool = true, onlyMine: Bool = false) {
        self.start = start
        self.end = max(start, end)
        self.movesHomeTasks = movesHomeTasks
        self.onlyMine = onlyMine ? true : nil
    }

    public var range: ClosedRange<LocalDate> { start...end }
    public func contains(_ day: LocalDate) -> Bool { range.contains(day) }
    /// The first day back.
    public var returnDay: LocalDate { end.adding(days: 1) }
    public var days: Int { start.days(until: end) + 1 }
}

extension Planner {
    /// Starts a vacation. Returns how many household chores were moved to the day after it.
    @discardableResult
    public mutating func startVacation(_ vacation: Vacation, actor: UUID?, now: Date = Date()) -> Int {
        for i in habits.indices where !habits[i].isArchived && !habits[i].isPausedNow {
            habits[i].pausedRanges.append(vacation.range)
        }
        // Away alone: the others cover for my turns (the turn itself waits for me).
        if let actor, !vacation.movesHomeTasks || vacation.onlyMine == true {
            setAway(actor, vacation.range)
        }
        guard vacation.movesHomeTasks else { return 0 }
        let homeTasks = Set(tasks.filter { task in
            guard task.kind == .home && !task.isDeleted else { return false }
            guard vacation.onlyMine == true else { return true }
            // Mine alone: what I share with someone, or anyone may do, can be done by those at home.
            return actor.map { task.assigneeIDs == [$0] } ?? false
        }.map(\.id))
        // Fixed-calendar chores (e.g. yearly ones) keep their planned date as the series anchor.
        let fixedSchedule = Set(tasks.filter { $0.recurrence?.anchor == .schedule }.map(\.id))
        var moved = 0
        for i in occurrences.indices where occurrences[i].isOpen && !occurrences[i].isUndated
            && homeTasks.contains(occurrences[i].taskID) && occurrences[i].effectiveDate <= vacation.end {
            // Not a "postpone": it mustn't count towards "you keep putting this off" tips.
            let from = occurrences[i].effectiveDate
            occurrences[i].effectiveDate = vacation.returnDay
            // Done right after the vacation still counts as on time (statistics, shells).
            if !fixedSchedule.contains(occurrences[i].taskID) { occurrences[i].scheduledDate = vacation.returnDay }
            events.append(.init(occurrenceID: occurrences[i].id, taskID: occurrences[i].taskID, kind: .edited,
                                fromDate: from, toDate: vacation.returnDay, actorID: actor, timestamp: now))
            moved += 1
        }
        return moved
    }

    /// Ends a vacation early (or cancels one that hasn't started): habits count again from `today`.
    /// Chores already moved stay on the day after the planned return.
    public mutating func endVacation(_ vacation: Vacation, today: LocalDate, actor: UUID? = nil) {
        if let actor { setAway(actor, today <= vacation.start ? nil : vacation.start...min(vacation.end, today.adding(days: -1))) }
        for i in habits.indices {
            guard let r = habits[i].pausedRanges.firstIndex(of: vacation.range) else { continue }
            if today <= vacation.start {
                habits[i].pausedRanges.remove(at: r)
            } else if today <= vacation.end {
                habits[i].pausedRanges[r] = vacation.start...today.adding(days: -1)
            }
        }
    }

    private mutating func setAway(_ member: UUID, _ range: ClosedRange<LocalDate>?) {
        for i in tasks.indices where tasks[i].rotationOrder?.contains(member) == true {
            tasks[i].rotation?.away.removeAll { $0.memberID == member }
            if let range { tasks[i].rotation?.away.append(.init(memberID: member, start: range.lowerBound, end: range.upperBound)) }
        }
    }
}
