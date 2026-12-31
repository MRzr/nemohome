import Foundation

// Her rule (0.28.0): what wasn't done on its day moves to today by itself.
//
// Nothing is rewritten in the stored data: the original day stays (the timetable, the statistics
// and the aquarium's grace week need it, and two iPhones can't disagree about it). Only the day
// things are shown on moves, so it also works for everything already left undone before the update.
extension Planner {
    /// How far back an undone habit is looked for (a monthly habit still finds its last day).
    static let habitCarryDays = 31

    /// The day whose check-in `habit` offers on Today: today when it is planned for today, else the
    /// last planned day left undone (until it is done, skipped or planned again), else nil.
    /// A late check-in is recorded on that original day, so the streak is whole again; it stays
    /// on Today as done until the end of the day it was ticked off.
    public func habitDay(_ habit: Habit, today: LocalDate, timeZone: TimeZone = .current) -> LocalDate? {
        guard !habit.isArchived else { return nil }
        switch HabitStats.status(of: habit, on: today, today: today, completions: habitCompletions) {
        case .paused: return nil
        case .notScheduled: break
        default: return today
        }
        // "3× a week" habits have no fixed day to miss.
        guard !habit.recurrence.isQuota else { return nil }
        let mine = habitCompletions.filter { $0.habitID == habit.id }
        for back in 1...Self.habitCarryDays {
            let day = today.adding(days: -back)
            let checks = mine.filter { $0.date == day }
            switch HabitStats.status(of: habit, on: day, today: today, completions: mine) {
            case .notScheduled:
                continue
            case .missed:
                // Written down as missed on purpose: closed.
                return checks.contains { $0.status == .missed } ? nil : day
            case .done, .skipped:
                let closedToday = checks.contains { LocalDate(date: $0.recordedAt, timeZone: timeZone) == today }
                return closedToday ? day : nil
            case .paused, .partial, .pending:
                return nil
            }
        }
        return nil
    }

    /// True when `habit` left undone on the past `day` is now offered on Today instead.
    public func isHabitMovedToToday(_ habit: Habit, from day: LocalDate, today: LocalDate) -> Bool {
        guard day < today, habitDay(habit, today: today) == day else { return false }
        return HabitStats.status(of: habit, on: day, today: today, completions: habitCompletions) == .missed
    }

    /// Task occurrences listed on `day`: open ones left undone are on today (not on their past day),
    /// done ones on the day they were really done when that was later than planned.
    public func shownOccurrences(on day: LocalDate, today: LocalDate, timeZone: TimeZone = .current) -> [TaskOccurrence] {
        var result = liveOccurrences.filter { !($0.isOpen && $0.isUndated) && $0.shownDay(today: today, timeZone: timeZone) == day }
        if day == today { result += undatedOccurrences }
        return result
    }
}

extension TaskOccurrence {
    /// The day the occurrence is listed on.
    public func shownDay(today: LocalDate, timeZone: TimeZone = .current) -> LocalDate {
        switch status {
        case .scheduled:
            return isUndated ? today : max(effectiveDate, today)
        case .done:
            return max(effectiveDate, closedAt.map { LocalDate(date: $0, timeZone: timeZone) } ?? effectiveDate)
        case .skipped:
            return effectiveDate
        }
    }
}
