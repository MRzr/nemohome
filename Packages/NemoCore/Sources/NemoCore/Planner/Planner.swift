import Foundation

/// The whole planning state plus every action the user can take on it.
///
/// A value type with no I/O: the app wraps it in an observable store and the
/// persistence layer saves it. Every rule from the spec (skip keeps the timetable,
/// postpone touches only one occurrence, history is never rewritten) lives here
/// and is covered by unit tests.
public struct Planner: Codable, Sendable {
    public var tasks: [TaskItem]
    public var occurrences: [TaskOccurrence]
    public var events: [OccurrenceEvent]
    public var habits: [Habit]
    public var habitCompletions: [HabitCompletion]

    public init(tasks: [TaskItem] = [], occurrences: [TaskOccurrence] = [], events: [OccurrenceEvent] = [],
                habits: [Habit] = [], habitCompletions: [HabitCompletion] = []) {
        self.tasks = tasks
        self.occurrences = occurrences
        self.events = events
        self.habits = habits
        self.habitCompletions = habitCompletions
    }

    public enum PlannerError: Error, Equatable {
        case notFound
        case alreadyClosed
        case notOpen
    }

    // MARK: - Lookup

    public func task(_ id: UUID) -> TaskItem? { tasks.first { $0.id == id } }
    public func occurrence(_ id: UUID) -> TaskOccurrence? { occurrences.first { $0.id == id } }
    public var activeTasks: [TaskItem] { tasks.filter { !$0.isDeleted } }
    public var deletedTasks: [TaskItem] { tasks.filter(\.isDeleted) }

    func index(ofOccurrence id: UUID) throws -> Int {
        guard let i = occurrences.firstIndex(where: { $0.id == id }) else { throw PlannerError.notFound }
        return i
    }

    func index(ofTask id: UUID) throws -> Int {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { throw PlannerError.notFound }
        return i
    }

    // MARK: - Creating tasks

    /// Adds a task and its first occurrence.
    /// - `date`: due day of a one-off task; ignored for recurring tasks (they start at the rule's start date).
    /// - `lastDone`: for a recurring task, the day it was last done before it was added to the app.
    ///   That day is kept in the history and the timetable continues from it, so the next
    ///   occurrence lands one interval later (possibly already overdue).
    @discardableResult
    public mutating func addTask(_ task: TaskItem, date: LocalDate?, lastDone: LocalDate? = nil, actor: UUID?,
                                 now: Date = Date(), today: LocalDate = .today()) -> TaskOccurrence? {
        defer {
            // Taking turns starts with the first time still to be done.
            if task.isRotating, let i = tasks.firstIndex(where: { $0.id == task.id }) { anchorRotation(at: i, startingWith: nil) }
        }
        var task = task
        // A one-off reminder without a date: kept open with no day, never overdue.
        if date == nil && task.recurrence == nil {
            tasks.append(task)
            var occ = createOccurrence(for: task, on: today, actor: actor, now: now)
            let i = occurrences.firstIndex { $0.id == occ.id }!
            occurrences[i].isUndated = true
            occ.isUndated = true
            return occ
        }
        if let lastDone, let original = task.recurrence {
            let rule = Self.rule(original, startingFrom: lastDone)
            task.recurrence = rule
            tasks.append(task)
            let past = createOccurrence(for: task, on: lastDone, actor: actor, now: now)
            let index = occurrences.firstIndex { $0.id == past.id }!
            occurrences[index].status = .done
            occurrences[index].closedAt = lastDone.at(hour: 12, minute: 0)
            occurrences[index].note = "Zadáno při vytvoření úkolu"
            events.append(.init(occurrenceID: past.id, taskID: task.id, kind: .completed, fromDate: lastDone,
                                actorID: actor, timestamp: now))
            let doneInPeriod = rule.quota.map { doneCount(taskID: task.id, period: $0.period, containing: lastDone) } ?? 0
            guard let next = RecurrenceEngine.nextDate(rule: rule, scheduledDate: lastDone, closedOn: lastDone,
                                                       action: .completed, doneInPeriod: doneInPeriod) else { return nil }
            return createOccurrence(for: task, on: next, actor: actor, now: now)
        }
        tasks.append(task)
        let first: LocalDate?
        if let rule = task.recurrence {
            first = rule.isQuota ? rule.startDate : RecurrenceEngine.firstDate(onOrAfter: rule.startDate, rule: rule)
        } else {
            first = date
        }
        guard let first else { return nil }
        return createOccurrence(for: task, on: first, actor: actor, now: now)
    }

    @discardableResult
    mutating func createOccurrence(for task: TaskItem, on date: LocalDate, actor: UUID?, now: Date) -> TaskOccurrence {
        let id = StableID.occurrence(taskID: task.id, scheduledDate: date)
        if let existing = occurrences.first(where: { $0.id == id }) { return existing }
        let occ = TaskOccurrence(id: id, taskID: task.id, scheduledDate: date, titleSnapshot: task.title)
        occurrences.append(occ)
        events.append(.init(occurrenceID: id, taskID: task.id, kind: .created, toDate: date, actorID: actor, timestamp: now))
        return occ
    }

    // MARK: - Actions on an occurrence

    /// ✓ Done. For a recurring task this creates the next occurrence.
    @discardableResult
    public mutating func complete(_ occurrenceID: UUID, on day: LocalDate, by actor: UUID?, note: String = "",
                                  now: Date = Date()) throws -> TaskOccurrence? {
        try close(occurrenceID, status: .done, on: day, by: actor, note: note, now: now)
    }

    /// Skip: today doesn't count as done; the next one follows the original timetable.
    @discardableResult
    public mutating func skip(_ occurrenceID: UUID, on day: LocalDate, by actor: UUID?, now: Date = Date()) throws -> TaskOccurrence? {
        try close(occurrenceID, status: .skipped, on: day, by: actor, note: "", now: now)
    }

    private mutating func close(_ occurrenceID: UUID, status: OccurrenceStatus, on day: LocalDate, by actor: UUID?,
                                note: String, now: Date) throws -> TaskOccurrence? {
        let i = try index(ofOccurrence: occurrenceID)
        guard occurrences[i].isOpen else { throw PlannerError.alreadyClosed }
        occurrences[i].status = status
        if occurrences[i].isUndated { occurrences[i].effectiveDate = day }
        occurrences[i].closedAt = now
        occurrences[i].closedBy = actor
        if !note.isEmpty { occurrences[i].note = note }
        let occ = occurrences[i]
        events.append(.init(occurrenceID: occ.id, taskID: occ.taskID, kind: status == .done ? .completed : .skipped,
                            fromDate: occ.effectiveDate, actorID: actor, timestamp: now))

        guard let task = task(occ.taskID), !task.isDeleted, let rule = task.recurrence else { return nil }
        let doneInPeriod = rule.quota.map { doneCount(taskID: task.id, period: $0.period, containing: day) } ?? 0
        guard let next = RecurrenceEngine.nextDate(rule: rule, scheduledDate: occ.scheduledDate, closedOn: day,
                                                   action: status == .done ? .completed : .skipped,
                                                   doneInPeriod: doneInPeriod) else { return nil }
        return createOccurrence(for: task, on: next, actor: actor, now: now)
    }

    /// Postpone: only this occurrence moves. The rule and later dates stay as they were.
    public mutating func postpone(_ occurrenceID: UUID, to date: LocalDate, by actor: UUID?, now: Date = Date()) throws {
        let i = try index(ofOccurrence: occurrenceID)
        guard occurrences[i].isOpen else { throw PlannerError.notOpen }
        let from = occurrences[i].effectiveDate
        if occurrences[i].isUndated {
            occurrences[i].isUndated = false
            occurrences[i].effectiveDate = date
            occurrences[i].scheduledDate = date
            events.append(.init(occurrenceID: occurrenceID, taskID: occurrences[i].taskID, kind: .edited,
                                toDate: date, actorID: actor, timestamp: now))
            return
        }
        guard from != date else { return }
        occurrences[i].effectiveDate = date
        occurrences[i].postponeCount += 1
        events.append(.init(occurrenceID: occurrenceID, taskID: occurrences[i].taskID, kind: .postponed,
                            fromDate: from, toDate: date, actorID: actor, timestamp: now))
    }

    /// Puts a one-off reminder on a day (or moves it to another day) without counting it as postponed.
    public mutating func setDate(_ occurrenceID: UUID, to date: LocalDate, by actor: UUID?, now: Date = Date()) throws {
        let i = try index(ofOccurrence: occurrenceID)
        guard occurrences[i].isOpen else { throw PlannerError.notOpen }
        guard occurrences[i].isUndated || occurrences[i].effectiveDate != date else { return }
        let from = occurrences[i].isUndated ? nil : occurrences[i].effectiveDate
        occurrences[i].isUndated = false
        occurrences[i].effectiveDate = date
        occurrences[i].scheduledDate = date
        events.append(.init(occurrenceID: occurrenceID, taskID: occurrences[i].taskID, kind: .edited,
                            fromDate: from, toDate: date, actorID: actor, timestamp: now))
    }

    /// Open one-off reminders whose day has passed: they never become overdue, they just stay
    /// on Today without a date until ticked off (her rule: a reminder only sits there).
    public func pastDatedReminders(today: LocalDate) -> [UUID] {
        liveOccurrences.filter { occ in
            guard occ.isOpen, !occ.isUndated, occ.effectiveDate < today,
                  let task = task(occ.taskID), task.kind == .reminder, task.recurrence == nil else { return false }
            return true
        }.map(\.id)
    }

    /// Turns a dated one-off reminder back into a reminder without a date.
    public mutating func removeDate(_ occurrenceID: UUID, today: LocalDate = .today(), by actor: UUID?, now: Date = Date()) throws {
        let i = try index(ofOccurrence: occurrenceID)
        guard occurrences[i].isOpen else { throw PlannerError.notOpen }
        guard !occurrences[i].isUndated else { return }
        let from = occurrences[i].effectiveDate
        occurrences[i].isUndated = true
        occurrences[i].effectiveDate = today
        occurrences[i].scheduledDate = today
        events.append(.init(occurrenceID: occurrenceID, taskID: occurrences[i].taskID, kind: .edited,
                            fromDate: from, actorID: actor, timestamp: now))
    }

    /// A rule re-anchored on the day a chore was last done (monthly/yearly days follow that day).
    public static func rule(_ rule: RecurrenceRule, startingFrom lastDone: LocalDate) -> RecurrenceRule {
        var rule = rule
        rule.startDate = lastDone
        switch rule.frequency {
        case .monthly(let n, .day):
            rule.frequency = .monthly(interval: n, day: .day(lastDone.day))
        case .yearly(let n, _, _):
            rule.frequency = .yearly(interval: n, month: lastDone.month, day: lastDone.day)
        default:
            break
        }
        return rule
    }

    /// The date the next occurrence gets when a chore was last done on `lastDone` (form preview).
    public static func nextDate(for rule: RecurrenceRule, lastDone: LocalDate) -> LocalDate? {
        let rule = Self.rule(rule, startingFrom: lastDone)
        return RecurrenceEngine.nextDate(rule: rule, scheduledDate: lastDone, closedOn: lastDone,
                                         action: .completed, doneInPeriod: rule.isQuota ? 1 : 0)
    }

    /// Undo a completion or skip. Removes the follow-up occurrence it created if nobody touched it yet.
    public mutating func reopen(_ occurrenceID: UUID, by actor: UUID?, now: Date = Date()) throws {
        let i = try index(ofOccurrence: occurrenceID)
        guard !occurrences[i].isOpen else { return }
        let occ = occurrences[i]
        occurrences[i].status = .scheduled
        occurrences[i].closedAt = nil
        occurrences[i].closedBy = nil
        if let spawned = occurrences.firstIndex(where: {
            $0.taskID == occ.taskID && $0.isOpen && $0.scheduledDate > occ.scheduledDate && $0.postponeCount == 0
        }) {
            let spawnedID = occurrences[spawned].id
            occurrences.remove(at: spawned)
            events.removeAll { $0.occurrenceID == spawnedID }
        }
        events.append(.init(occurrenceID: occ.id, taskID: occ.taskID, kind: .reopened, actorID: actor, timestamp: now))
    }

    public mutating func setNote(_ note: String, on occurrenceID: UUID) throws {
        let i = try index(ofOccurrence: occurrenceID)
        occurrences[i].note = note
    }

    /// "Change only this occurrence": title/time override, the task definition stays.
    public mutating func editOccurrenceOnly(_ occurrenceID: UUID, title: String?, time: TimeOfDay?, date: LocalDate?,
                                            by actor: UUID?, now: Date = Date()) throws {
        let i = try index(ofOccurrence: occurrenceID)
        occurrences[i].overrideTitle = title
        occurrences[i].overrideTime = time
        events.append(.init(occurrenceID: occurrenceID, taskID: occurrences[i].taskID, kind: .edited,
                            actorID: actor, timestamp: now))
        if let date, date != occurrences[i].effectiveDate {
            try postpone(occurrenceID, to: date, by: actor, now: now)
        }
    }

    // MARK: - Editing the definition

    public enum EditScope: Sendable { case thisOccurrence, allFuture }

    /// Changes the task. With `.allFuture` and a changed rule, the open occurrence is
    /// re-planned from `today` on the new rule; closed history is untouched.
    public mutating func updateTask(_ updated: TaskItem, today: LocalDate, by actor: UUID?, now: Date = Date()) throws {
        let i = try index(ofTask: updated.id)
        let old = tasks[i]
        let turn = currentTurn(of: updated.id)
        tasks[i] = updated
        defer {
            if old.rotation != updated.rotation {
                anchorRotation(at: i, startingWith: nil)
            } else if old.recurrence != updated.recurrence {
                // A new rule could read the history differently: whoever is up now stays up.
                anchorRotation(at: i, startingWith: turn)
            }
        }
        guard old.recurrence != updated.recurrence else { return }

        // Drop untouched open occurrences and plan the next one on the new rule.
        let open = occurrences.filter { $0.taskID == updated.id && $0.isOpen }
        let keepPostponed = open.filter { $0.wasPostponed }
        occurrences.removeAll { $0.taskID == updated.id && $0.isOpen && !$0.wasPostponed }
        guard keepPostponed.isEmpty else { return }
        if let rule = updated.recurrence {
            let from = max(today, rule.startDate)
            let first = rule.isQuota ? from : RecurrenceEngine.firstDate(onOrAfter: from, rule: rule)
            if let first { createOccurrence(for: updated, on: first, actor: actor, now: now) }
        } else if let previous = open.first {
            createOccurrence(for: updated, on: previous.effectiveDate, actor: actor, now: now)
        }
    }

    // MARK: - Delete, restore, duplicate

    public mutating func deleteTask(_ taskID: UUID, now: Date = Date()) throws {
        let i = try index(ofTask: taskID)
        tasks[i].deletedAt = now
    }

    public mutating func restoreTask(_ taskID: UUID) throws {
        let i = try index(ofTask: taskID)
        tasks[i].deletedAt = nil
    }

    /// Removes tasks deleted more than `days` ago, with their history.
    public mutating func purgeTrash(olderThan days: Int, now: Date = Date()) {
        let limit = now.addingTimeInterval(-Double(days) * 86_400)
        let purge = Set(tasks.filter { ($0.deletedAt ?? .distantFuture) < limit }.map(\.id))
        tasks.removeAll { purge.contains($0.id) }
        occurrences.removeAll { purge.contains($0.taskID) }
        events.removeAll { purge.contains($0.taskID) }
    }

    @discardableResult
    public mutating func duplicateTask(_ taskID: UUID, today: LocalDate, actor: UUID?, now: Date = Date()) throws -> TaskItem {
        let original = try tasks[index(ofTask: taskID)]
        var copy = original
        copy.id = UUID()
        copy.title = original.title + " (kopie)"
        copy.createdAt = now
        copy.deletedAt = nil
        if var rule = copy.recurrence {
            rule.startDate = max(today, rule.startDate)
            copy.recurrence = rule
        }
        let date = occurrences.first { $0.taskID == taskID && $0.isOpen }?.effectiveDate ?? today
        addTask(copy, date: date, actor: actor, now: now)
        return copy
    }

    // MARK: - Queries

    /// Open occurrences due on `day` (not including overdue ones).
    public func openOccurrences(on day: LocalDate) -> [TaskOccurrence] {
        liveOccurrences.filter { $0.isOpen && !$0.isUndated && $0.effectiveDate == day }
    }

    /// Open reminders with no date, oldest first.
    public var undatedOccurrences: [TaskOccurrence] {
        liveOccurrences.filter { $0.isOpen && $0.isUndated }.sorted { $0.effectiveDate < $1.effectiveDate }
    }

    public func overdueOccurrences(today: LocalDate) -> [TaskOccurrence] {
        liveOccurrences.filter { $0.isOverdue(today: today) }.sorted { $0.effectiveDate < $1.effectiveDate }
    }

    /// Occurrences closed on a day (done or skipped, by the day they were shown on).
    public func closedOccurrences(on day: LocalDate) -> [TaskOccurrence] {
        liveOccurrences.filter { !$0.isOpen && $0.effectiveDate == day }
    }

    public func upcomingOccurrences(after day: LocalDate, through end: LocalDate) -> [TaskOccurrence] {
        liveOccurrences.filter { $0.isOpen && !$0.isUndated && $0.effectiveDate > day && $0.effectiveDate <= end }
            .sorted { $0.effectiveDate < $1.effectiveDate }
    }

    /// Occurrences of tasks that aren't in the trash.
    public var liveOccurrences: [TaskOccurrence] {
        let deleted = Set(tasks.filter(\.isDeleted).map(\.id))
        return occurrences.filter { !deleted.contains($0.taskID) }
    }

    public func history(of taskID: UUID) -> [TaskOccurrence] {
        occurrences.filter { $0.taskID == taskID && !$0.isOpen }
            .sorted { ($0.closedAt ?? .distantPast) > ($1.closedAt ?? .distantPast) }
    }

    public func lastCompletion(of taskID: UUID) -> TaskOccurrence? {
        history(of: taskID).first { $0.status == .done }
    }

    public func nextOpenOccurrence(of taskID: UUID) -> TaskOccurrence? {
        occurrences.filter { $0.taskID == taskID && $0.isOpen }.min { $0.effectiveDate < $1.effectiveDate }
    }

    /// Future dates a recurring task will appear on, for the calendar. Only the open
    /// occurrence is stored; later dates are projected from the rule and not saved.
    public func projectedDates(of taskID: UUID, through end: LocalDate) -> [LocalDate] {
        guard let task = task(taskID), !task.isDeleted, let rule = task.recurrence, !rule.isQuota,
              let open = nextOpenOccurrence(of: taskID) else { return [] }
        var dates: [LocalDate] = []
        var cursor = open.scheduledDate
        while dates.count < 400 {
            let next: LocalDate?
            if rule.anchor == .completion {
                next = RecurrenceEngine.adding(intervalOf: rule, to: cursor)
            } else {
                next = RecurrenceEngine.firstDate(after: cursor, rule: rule)
            }
            guard let next, next <= end else { break }
            if let ruleEnd = rule.endDate, next > ruleEnd { break }
            dates.append(next)
            cursor = next
        }
        return dates
    }

    func doneCount(taskID: UUID, period: RecurrenceRule.QuotaPeriod, containing day: LocalDate) -> Int {
        let (start, end) = Planner.bounds(of: period, containing: day)
        return occurrences.filter {
            $0.taskID == taskID && $0.status == .done && $0.effectiveDate >= start && $0.effectiveDate <= end
        }.count
    }

    static func bounds(of period: RecurrenceRule.QuotaPeriod, containing day: LocalDate) -> (LocalDate, LocalDate) {
        switch period {
        case .week: return (day.startOfWeek, day.startOfWeek.adding(days: 6))
        case .month: return (day.startOfMonth, day.endOfMonth)
        }
    }

    // MARK: - Habits

    public mutating func addHabit(_ habit: Habit) {
        habits.append(habit)
    }

    public mutating func updateHabit(_ habit: Habit) {
        guard let i = habits.firstIndex(where: { $0.id == habit.id }) else { return }
        habits[i] = habit
    }

    public mutating func deleteHabit(_ habitID: UUID) {
        habits.removeAll { $0.id == habitID }
        habitCompletions.removeAll { $0.habitID == habitID }
    }

    /// Records done / skipped / missed for one check-in, or clears it with `nil`.
    public mutating func setHabit(_ habitID: UUID, on day: LocalDate, slot: Int = 0, status: HabitCheckStatus?,
                                  note: String = "", now: Date = Date()) {
        habitCompletions.removeAll { $0.habitID == habitID && $0.date == day && $0.slot == slot }
        if let status {
            habitCompletions.append(.init(habitID: habitID, date: day, slot: slot, status: status, note: note, recordedAt: now))
        }
    }

    /// "Na zítra" for a habit: today is skipped (no broken streak). A habit done every few days
    /// (every N days, or every N weeks on the start's weekday) moves its whole series so the next
    /// time is tomorrow; earlier days keep their old timetable. Returns true when the series moved.
    @discardableResult
    public mutating func postponeHabitToTomorrow(_ habitID: UUID, today: LocalDate, now: Date = Date()) -> Bool {
        guard let i = habits.firstIndex(where: { $0.id == habitID }) else { return false }
        let habit = habits[i]
        let doneSlots = Set(habitCompletions.filter { $0.habitID == habitID && $0.date == today && $0.status == .done }.map(\.slot))
        for slot in 0..<max(1, habit.timesPerDay) where !doneSlots.contains(slot) {
            setHabit(habitID, on: today, slot: slot, status: .skipped, now: now)
        }
        let rule = habit.recurrence
        let movable: Bool
        switch rule.frequency {
        case .daily(let n): movable = n > 1
        case .weekly(_, let days): movable = days.isEmpty
        default: movable = false
        }
        guard movable, !rule.isQuota, rule.startDate <= today, RecurrenceEngine.isScheduled(today, rule: rule) else { return false }
        var old = rule
        old.endDate = today
        var moved = rule
        moved.startDate = today.adding(days: 1)
        habits[i].earlierRules = (habit.earlierRules ?? []) + [old]
        habits[i].recurrence = moved
        return true
    }

    public mutating func pauseHabit(_ habitID: UUID, from day: LocalDate) {
        guard let i = habits.firstIndex(where: { $0.id == habitID }), !habits[i].isPausedNow else { return }
        habits[i].pausedRanges.append(day...LocalDate.distantFuture)
    }

    public mutating func resumeHabit(_ habitID: UUID, on day: LocalDate) {
        guard let i = habits.firstIndex(where: { $0.id == habitID }),
              let r = habits[i].pausedRanges.firstIndex(where: { $0.upperBound == .distantFuture }) else { return }
        let start = habits[i].pausedRanges[r].lowerBound
        if day <= start {
            habits[i].pausedRanges.remove(at: r)
        } else {
            habits[i].pausedRanges[r] = start...day.adding(days: -1)
        }
    }

    public func completions(of habitID: UUID) -> [HabitCompletion] {
        habitCompletions.filter { $0.habitID == habitID }
    }
}
