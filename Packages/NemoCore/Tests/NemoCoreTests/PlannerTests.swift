import XCTest
@testable import NemoCore

final class PlannerTests: XCTestCase {
    let me = UUID()
    let now = Date(timeIntervalSince1970: 1_797_000_000)

    func makeWeeklyChore(_ planner: inout Planner, start: LocalDate = LocalDate(2026, 11, 1)) -> (TaskItem, TaskOccurrence) {
        let task = TaskItem(kind: .home, title: "Vyčistit koupelnu", recurrence: .weekly(on: [.thursday], from: start))
        let occ = planner.addTask(task, date: start, actor: me, now: now)!
        return (task, occ)
    }

    func testFirstOccurrenceIsFirstScheduledDay() {
        var planner = Planner()
        let (_, occ) = makeWeeklyChore(&planner)
        XCTAssertEqual(occ.scheduledDate, LocalDate(2026, 11, 5))
    }

    func testPostponeMovesOnlyThisOccurrence() throws {
        var planner = Planner()
        let (task, occ) = makeWeeklyChore(&planner)
        try planner.postpone(occ.id, to: LocalDate(2026, 11, 7), by: me, now: now)
        let moved = planner.occurrence(occ.id)!
        XCTAssertEqual(moved.scheduledDate, LocalDate(2026, 11, 5))
        XCTAssertEqual(moved.effectiveDate, LocalDate(2026, 11, 7))
        XCTAssertEqual(moved.postponeCount, 1)
        XCTAssertEqual(planner.task(task.id)?.recurrence, task.recurrence)

        let next = try planner.complete(occ.id, on: LocalDate(2026, 11, 7), by: me, now: now)
        XCTAssertEqual(next?.scheduledDate, LocalDate(2026, 11, 12))
    }

    func testSkipCreatesNextOnScheduleAndIsNotDone() throws {
        var planner = Planner()
        let (task, occ) = makeWeeklyChore(&planner)
        let next = try planner.skip(occ.id, on: LocalDate(2026, 11, 5), by: me, now: now)
        XCTAssertEqual(planner.occurrence(occ.id)?.status, .skipped)
        XCTAssertEqual(next?.scheduledDate, LocalDate(2026, 11, 12))
        XCTAssertNil(planner.lastCompletion(of: task.id))
    }

    func testHistoryIsKeptAfterRuleChange() throws {
        var planner = Planner()
        var (task, occ) = makeWeeklyChore(&planner)
        try planner.complete(occ.id, on: LocalDate(2026, 11, 5), by: me, note: "Bez čisticího prostředku", now: now)
        task.recurrence = .monthly(day: .day(1), from: LocalDate(2026, 11, 1))
        try planner.updateTask(task, today: LocalDate(2026, 11, 8), by: me, now: now)

        let history = planner.history(of: task.id)
        XCTAssertEqual(history.count, 1)
        XCTAssertEqual(history.first?.scheduledDate, LocalDate(2026, 11, 5))
        XCTAssertEqual(history.first?.note, "Bez čisticího prostředku")
        XCTAssertEqual(planner.nextOpenOccurrence(of: task.id)?.scheduledDate, LocalDate(2026, 12, 1))
        XCTAssertEqual(planner.occurrences.filter { $0.taskID == task.id && $0.isOpen }.count, 1)
    }

    func testReopenRemovesUntouchedFollowUp() throws {
        var planner = Planner()
        let (task, occ) = makeWeeklyChore(&planner)
        try planner.complete(occ.id, on: LocalDate(2026, 11, 5), by: me, now: now)
        XCTAssertEqual(planner.occurrences.filter { $0.taskID == task.id }.count, 2)
        try planner.reopen(occ.id, by: me, now: now)
        XCTAssertEqual(planner.occurrences.filter { $0.taskID == task.id }.count, 1)
        XCTAssertTrue(planner.occurrence(occ.id)!.isOpen)
    }

    func testCompletingTwiceIsRejected() throws {
        var planner = Planner()
        let (_, occ) = makeWeeklyChore(&planner)
        try planner.complete(occ.id, on: LocalDate(2026, 11, 5), by: me, now: now)
        XCTAssertThrowsError(try planner.complete(occ.id, on: LocalDate(2026, 11, 5), by: me, now: now))
    }

    func testOneOffTaskHasNoFollowUp() throws {
        var planner = Planner()
        let task = TaskItem(kind: .reminder, title: "Zaplatit fakturu", priority: .high)
        let occ = planner.addTask(task, date: LocalDate(2026, 12, 19), actor: me, now: now)!
        XCTAssertNil(try planner.complete(occ.id, on: LocalDate(2026, 12, 19), by: me, now: now))
    }

    func testOverdueAndTrash() throws {
        var planner = Planner()
        let task = TaskItem(kind: .reminder, title: "Zavolat na úřad")
        let occ = planner.addTask(task, date: LocalDate(2026, 12, 17), actor: me, now: now)!
        XCTAssertEqual(planner.overdueOccurrences(today: LocalDate(2026, 12, 19)).map(\.id), [occ.id])
        try planner.deleteTask(task.id, now: now)
        XCTAssertTrue(planner.overdueOccurrences(today: LocalDate(2026, 12, 19)).isEmpty)
        try planner.restoreTask(task.id)
        XCTAssertEqual(planner.overdueOccurrences(today: LocalDate(2026, 12, 19)).count, 1)
        try planner.deleteTask(task.id, now: now)
        planner.purgeTrash(olderThan: 30, now: now.addingTimeInterval(31 * 86_400))
        XCTAssertTrue(planner.tasks.isEmpty)
        XCTAssertTrue(planner.occurrences.isEmpty)
    }

    /// "Zpět" after "Odložit" puts back the planner from before it: nothing of the move may stay stored.
    func testUndoingPostponeLeavesNoTrace() throws {
        let sample = SampleData.make(today: LocalDate(2027, 1, 2))
        var state = NemoState(planner: sample.planner, household: sample.household, members: sample.members,
                              rooms: sample.rooms, categories: sample.categories,
                              notificationSettings: NotificationSettings())
        let before = state.planner
        let stored = try RecordCodec.records(from: state)
        let occurrences = state.planner.liveOccurrences.filter(\.isOpen)
        // With a date and without one, each with a time and without it.
        let kinds = Set(occurrences.map { "\($0.isUndated) \(state.planner.task($0.taskID)?.dueTime != nil)" })
        XCTAssertTrue(kinds.isSuperset(of: ["false true", "false false", "true false"]))
        for occ in occurrences {
            for undated in [occ.isUndated, true] {
                state.planner = before
                if undated && !occ.isUndated { try state.planner.removeDate(occ.id, today: LocalDate(2027, 1, 2), by: nil, now: now) }
                let start = state.planner
                let first = undated == occ.isUndated ? stored : try RecordCodec.records(from: state)
                try state.planner.postpone(occ.id, to: LocalDate(2027, 2, 5), by: me, now: now)
                XCTAssertFalse(RecordCodec.changes(from: first, to: try RecordCodec.records(from: state)).upserts.isEmpty)
                state.planner = start
                XCTAssertTrue(RecordCodec.changes(from: first, to: try RecordCodec.records(from: state)).isEmpty)
                XCTAssertEqual(state.planner.occurrence(occ.id)?.isUndated, undated)
            }
        }
    }

    func testDuplicate() throws {
        var planner = Planner()
        let (task, _) = makeWeeklyChore(&planner)
        let copy = try planner.duplicateTask(task.id, today: LocalDate(2026, 12, 19), actor: me, now: now)
        XCTAssertNotEqual(copy.id, task.id)
        XCTAssertEqual(planner.nextOpenOccurrence(of: copy.id)?.scheduledDate, LocalDate(2026, 12, 24))
    }

    func testProjectionForCalendarIsNotStored() {
        var planner = Planner()
        let (task, _) = makeWeeklyChore(&planner)
        let projected = planner.projectedDates(of: task.id, through: LocalDate(2026, 11, 30))
        XCTAssertEqual(projected, [LocalDate(2026, 11, 12), LocalDate(2026, 11, 19), LocalDate(2026, 11, 26)])
        XCTAssertEqual(planner.occurrences.count, 1)
    }

    func testOfflineDoubleCompletionProducesSameNextID() throws {
        // Two devices complete the same occurrence offline; both create "the next one".
        var a = Planner()
        let (_, occ) = makeWeeklyChore(&a)
        var b = a
        let nextA = try a.complete(occ.id, on: LocalDate(2026, 11, 5), by: me, now: now)
        let nextB = try b.complete(occ.id, on: LocalDate(2026, 11, 5), by: UUID(), now: now)
        XCTAssertEqual(nextA?.id, nextB?.id)
    }

    func testMorningSummaryText() throws {
        var planner = Planner()
        let today = LocalDate(2026, 12, 19)
        for name in ["Čtení", "Vitamíny", "Pleť"] {
            planner.addHabit(Habit(name: name, emoji: "⭐️", colorHex: "#000000", recurrence: .everyDay(from: today)))
        }
        for name in ["Vytřít", "Povlečení"] {
            planner.addTask(TaskItem(kind: .home, title: name), date: today, actor: me, now: now)
        }
        planner.addTask(TaskItem(kind: .reminder, title: "Lékař", priority: .high), date: today, actor: me, now: now)
        let summary = DailySummary.build(planner: planner, today: today, memberID: me)
        XCTAssertEqual(summary.total, 6)
        XCTAssertEqual(summary.morningMessage.body,
                       "Dnes tě čeká 3 návyky, 2 úkoly v domácnosti a 1 důležitá připomínka. Celkem 6 úkolů. Zvládneš to!")
    }

    func testSampleDataBuilds() {
        let today = LocalDate(2026, 12, 19)
        let sample = SampleData.make(today: today, now: today.at(hour: 9, minute: 0))
        XCTAssertFalse(sample.planner.habits.isEmpty)
        XCTAssertFalse(sample.planner.habitCompletions.isEmpty)
        XCTAssertTrue(sample.planner.tasks.allSatisfy { $0.kind == .reminder })
        // Every recurring task has exactly one open occurrence.
        for task in sample.planner.tasks where task.isRecurring {
            XCTAssertEqual(sample.planner.occurrences.filter { $0.taskID == task.id && $0.isOpen }.count, 1, task.title)
        }
    }
}

final class HabitStatsTests: XCTestCase {
    let today = LocalDate(2026, 12, 19)

    func habit(_ rule: RecurrenceRule, timesPerDay: Int = 1) -> Habit {
        Habit(name: "Test", emoji: "⭐️", colorHex: "#000000", recurrence: rule, timesPerDay: timesPerDay)
    }

    func testSkipDoesNotBreakOrExtendStreak() {
        var planner = Planner()
        let h = habit(.everyDay(from: today.adding(days: -5)))
        planner.addHabit(h)
        planner.setHabit(h.id, on: today.adding(days: -5), status: .done)
        planner.setHabit(h.id, on: today.adding(days: -4), status: .missed)
        planner.setHabit(h.id, on: today.adding(days: -3), status: .done)
        planner.setHabit(h.id, on: today.adding(days: -2), status: .skipped)
        planner.setHabit(h.id, on: today.adding(days: -1), status: .done)
        let s = HabitStats.summary(of: h, today: today, completions: planner.habitCompletions)
        XCTAssertEqual(s.currentStreak, 2) // today pending doesn't break it
        XCTAssertEqual(s.longestStreak, 2)
        XCTAssertEqual(s.totalDone, 3)
        XCTAssertEqual(s.rate7!, 3.0 / 4.0, accuracy: 0.0001) // skipped and today left out
    }

    func testMissingDayIsMissedNotDone() {
        let h = habit(.everyDay(from: today.adding(days: -2)))
        XCTAssertEqual(HabitStats.status(of: h, on: today.adding(days: -1), today: today, completions: []), .missed)
        XCTAssertEqual(HabitStats.status(of: h, on: today, today: today, completions: []), .pending)
    }

    func testPauseKeepsStreak() {
        var planner = Planner()
        let h = habit(.everyDay(from: today.adding(days: -6)))
        planner.addHabit(h)
        for d in [-6, -5, -1] { planner.setHabit(h.id, on: today.adding(days: d), status: .done) }
        planner.pauseHabit(h.id, from: today.adding(days: -4))
        planner.resumeHabit(h.id, on: today.adding(days: -1))
        let paused = planner.habits[0]
        XCTAssertEqual(HabitStats.status(of: paused, on: today.adding(days: -3), today: today,
                                         completions: planner.habitCompletions), .paused)
        XCTAssertEqual(HabitStats.summary(of: paused, today: today, completions: planner.habitCompletions).currentStreak, 3)
    }

    func testMorningAndEveningNeedsBoth() {
        var planner = Planner()
        let h = habit(.everyDay(from: today.adding(days: -1)), timesPerDay: 2)
        planner.addHabit(h)
        planner.setHabit(h.id, on: today.adding(days: -1), slot: 0, status: .done)
        planner.setHabit(h.id, on: today, slot: 0, status: .done)
        XCTAssertEqual(HabitStats.status(of: h, on: today.adding(days: -1), today: today, completions: planner.habitCompletions), .missed)
        XCTAssertEqual(HabitStats.status(of: h, on: today, today: today, completions: planner.habitCompletions), .partial)
    }

    func testWeeklyQuotaStreakCountsWeeks() {
        var planner = Planner()
        // Start Monday 30 Nov 2026; three full weeks before the current one.
        let h = habit(.init(frequency: .timesPerWeek(3), startDate: LocalDate(2026, 11, 30)))
        planner.addHabit(h)
        let done: [LocalDate] = [
            LocalDate(2026, 11, 30), LocalDate(2026, 12, 2), LocalDate(2026, 12, 4),   // week 1: met
            LocalDate(2026, 12, 7), LocalDate(2026, 12, 9),                            // week 2: failed
            LocalDate(2026, 12, 14), LocalDate(2026, 12, 15), LocalDate(2026, 12, 18), // week 3: met
            LocalDate(2026, 12, 19),                                                   // still the current week
        ]
        for d in done { planner.setHabit(h.id, on: d, status: .done) }
        let s = HabitStats.summary(of: h, today: today, completions: planner.habitCompletions)
        XCTAssertEqual(s.streakUnit, .weeks)
        XCTAssertEqual(s.currentStreak, 1)
        XCTAssertEqual(s.longestStreak, 1)
        XCTAssertEqual(s.totalDone, 9)
    }
}

final class QuickParserTests: XCTestCase {
    let today = LocalDate(2026, 12, 19) // Saturday
    let parser = QuickParser(roomNames: Room.presets().map(\.name))

    func testRecurringChoreWithRoom() {
        let r = parser.parse("vyčistit troubu každé 2 měsíce kuchyně", today: today)
        XCTAssertEqual(r.title, "Vyčistit troubu")
        XCTAssertEqual(r.roomName, "Kuchyně")
        XCTAssertEqual(r.rule?.frequency, .monthly(interval: 2, day: .day(19)))
    }

    func testDateTimeAndPriority() {
        let r = parser.parse("koupit dárek zítra 18:00 !", today: today)
        XCTAssertEqual(r.title, "Koupit dárek")
        XCTAssertEqual(r.date, LocalDate(2026, 12, 20))
        XCTAssertEqual(r.time, TimeOfDay(18, 0))
        XCTAssertEqual(r.priority, .high)
        XCTAssertNil(r.rule)
    }

    func testWeekdayDateAndQuota() {
        XCTAssertEqual(parser.parse("zavolat na úřad v pondělí", today: today).date, LocalDate(2026, 12, 21))
        let r = parser.parse("cvičení 3× týdně", today: today)
        XCTAssertEqual(r.title, "Cvičení")
        XCTAssertEqual(r.rule?.frequency, .timesPerWeek(3))
    }

    func testNamedWeekdayRuleAndLocativeRoom() {
        let r = parser.parse("vyčistit sprchový kout každý čtvrtek v koupelně", today: today)
        XCTAssertEqual(r.title, "Vyčistit sprchový kout")
        XCTAssertEqual(r.roomName, "Koupelna")
        XCTAssertEqual(r.rule?.frequency, .weekly(interval: 1, weekdays: [.thursday]))
    }

    func testExplicitDate() {
        XCTAssertEqual(parser.parse("zaplatit pojistku 5.1.", today: today).date, LocalDate(2027, 1, 5))
    }
}

final class FeedbackRound1Tests: XCTestCase {
    let me = UUID()
    let now = Date(timeIntervalSince1970: 1_797_000_000)

    func testLastDoneStartsTimetableFromThatDay() {
        var planner = Planner()
        let today = LocalDate(2026, 12, 19)
        let task = TaskItem(kind: .home, title: "Vyčistit pračku",
                            recurrence: .monthly(day: .day(today.day), from: today))
        let next = planner.addTask(task, date: today, lastDone: LocalDate(2026, 11, 2), actor: me, now: now)
        XCTAssertEqual(next?.scheduledDate, LocalDate(2026, 12, 2)) // already overdue: correct
        XCTAssertEqual(planner.lastCompletion(of: task.id)?.scheduledDate, LocalDate(2026, 11, 2))
        XCTAssertEqual(planner.occurrences.filter { $0.taskID == task.id && $0.isOpen }.count, 1)
    }

    func testLastDoneWithCompletionAnchor() {
        var planner = Planner()
        let today = LocalDate(2026, 12, 19)
        let task = TaskItem(kind: .home, title: "Posekat",
                            recurrence: .everyDays(10, from: today, anchor: .completion))
        let next = planner.addTask(task, date: today, lastDone: LocalDate(2026, 12, 15), actor: me, now: now)
        XCTAssertEqual(next?.scheduledDate, LocalDate(2026, 12, 25))
    }

    func testLegacySingleAssigneeDecodes() throws {
        let id = UUID(), member = UUID()
        let json = """
        {"id":"\(id)","kind":"home","title":"Vysát","notes":"","priority":0,"reminderOffsets":[],
         "assigneeID":"\(member)","isShared":true,"createdAt":0}
        """
        let task = try JSONDecoder().decode(TaskItem.self, from: Data(json.utf8))
        XCTAssertEqual(task.assigneeIDs, [member])
        let roundTrip = try JSONDecoder().decode(TaskItem.self, from: JSONEncoder().encode(task))
        XCTAssertEqual(roundTrip, task)
    }

    func testSuggestionsCoverPresetRooms() {
        for room in Room.presets() {
            XCTAssertFalse(ChoreSuggestion.forRoom(named: room.name).isEmpty, room.name)
        }
        let floor = ChoreSuggestion("Vytřít podlahu", .timesPerWeek(2)).rule(from: LocalDate(2026, 12, 19))
        XCTAssertEqual(floor.frequency, .daily(interval: 3))
        XCTAssertEqual(floor.anchor, .completion)
        XCTAssertEqual(ChoreSuggestion("Trouba", .months(2)).czechInterval, "Každé 2 měsíce")
    }
}

final class UndatedReminderTests: XCTestCase {
    func testUndatedReminderIsNeverOverdueAndGetsDateWhenScheduled() throws {
        var planner = Planner()
        let today = LocalDate(2026, 12, 19)
        let task = TaskItem(kind: .reminder, title: "Koupit žárovky")
        let occ = planner.addTask(task, date: nil, actor: nil, today: today)!
        XCTAssertTrue(occ.isUndated)
        XCTAssertTrue(planner.overdueOccurrences(today: LocalDate(2027, 1, 30)).isEmpty)
        XCTAssertTrue(planner.openOccurrences(on: today).isEmpty)
        XCTAssertEqual(planner.undatedOccurrences.map(\.id), [occ.id])

        try planner.postpone(occ.id, to: LocalDate(2026, 12, 22), by: nil)
        let dated = planner.occurrence(occ.id)!
        XCTAssertFalse(dated.isUndated)
        XCTAssertEqual(dated.postponeCount, 0)
        XCTAssertEqual(planner.openOccurrences(on: LocalDate(2026, 12, 22)).count, 1)
    }

    func testRemovingDateMakesReminderUndated() throws {
        var planner = Planner()
        let today = LocalDate(2026, 12, 19)
        let occ = planner.addTask(TaskItem(kind: .reminder, title: "Y"), date: LocalDate(2026, 12, 10), actor: nil, today: today)!
        XCTAssertEqual(planner.overdueOccurrences(today: today).count, 1)
        try planner.removeDate(occ.id, today: today, by: nil)
        XCTAssertTrue(planner.overdueOccurrences(today: today).isEmpty)
        XCTAssertEqual(planner.undatedOccurrences.count, 1)
    }

    func testLastDonePreviewMatchesAddTask() {
        let today = LocalDate(2026, 12, 19)
        let rule = RecurrenceRule.monthly(day: .day(today.day), from: today)
        XCTAssertEqual(Planner.nextDate(for: rule, lastDone: LocalDate(2026, 11, 2)), LocalDate(2026, 12, 2))
        var planner = Planner()
        let next = planner.addTask(TaskItem(kind: .home, title: "Z", recurrence: rule), date: today,
                                   lastDone: LocalDate(2026, 11, 2), actor: nil)
        XCTAssertEqual(next?.scheduledDate, LocalDate(2026, 12, 2))
    }

    func testCompletingUndatedRecordsTheDay() throws {
        var planner = Planner()
        let occ = planner.addTask(TaskItem(kind: .reminder, title: "X"), date: nil, actor: nil, today: LocalDate(2026, 12, 1))!
        try planner.complete(occ.id, on: LocalDate(2026, 12, 19), by: nil)
        XCTAssertEqual(planner.closedOccurrences(on: LocalDate(2026, 12, 19)).count, 1)
    }

    func testOldOccurrenceJSONDecodes() throws {
        let json = """
        {"id":"\(UUID())","taskID":"\(UUID())","scheduledDate":{"year":2026,"month":12,"day":1},
         "effectiveDate":{"year":2026,"month":12,"day":1},"status":"scheduled","postponeCount":0,"note":"","titleSnapshot":"A"}
        """
        let occ = try JSONDecoder().decode(TaskOccurrence.self, from: Data(json.utf8))
        XCTAssertFalse(occ.isUndated)
    }
}

final class ChoreIntervalTests: XCTestCase {
    let today = LocalDate(2026, 12, 19)

    func testLastDoneMovesNextByInterval() {
        let rule = ChoreInterval(2, .weeks).rule(from: today)
        XCTAssertEqual(Planner.nextDate(for: rule, lastDone: LocalDate(2026, 12, 10)), LocalDate(2026, 12, 24))
        let monthly = ChoreInterval(3, .months).rule(from: today)
        XCTAssertEqual(Planner.nextDate(for: monthly, lastDone: LocalDate(2026, 10, 31)), LocalDate(2027, 1, 31))
    }

    func testFirstDateStartsThereAndCompletionCountsFromDoneDay() throws {
        var planner = Planner()
        let first = LocalDate(2026, 12, 23)
        let task = TaskItem(kind: .home, title: "Okna", recurrence: ChoreInterval(10, .days).rule(from: first))
        let occ = planner.addTask(task, date: first, actor: nil, today: today)!
        XCTAssertEqual(occ.effectiveDate, first)
        // Done two days late: the next one is 10 days after the actual day.
        let next = try planner.complete(occ.id, on: LocalDate(2026, 12, 25), by: nil)
        XCTAssertEqual(next?.effectiveDate, LocalDate(2027, 1, 4))
    }

    func testCzechNamesAndMapping() {
        XCTAssertEqual(ChoreInterval(1, .days).czech, "Každý den")
        XCTAssertEqual(ChoreInterval(2, .weeks).czech, "Každé 2 týdny")
        XCTAssertEqual(ChoreInterval(5, .months).czech, "Každých 5 měsíců")
        XCTAssertEqual(ChoreInterval(1, .years).czech, "Každý rok")
        XCTAssertEqual(ChoreInterval(rule: .weekly(on: [.monday, .thursday], from: today)), ChoreInterval(3, .days))
        XCTAssertEqual(ChoreInterval(rule: ChoreInterval(4, .months).rule(from: today)), ChoreInterval(4, .months))
    }

    func testHabitTimingAndLegacyDecode() throws {
        var habit = Habit(name: "Krém", emoji: "🧴", colorHex: "#000000", recurrence: .everyDay(from: today))
        XCTAssertEqual(habit.timing, .morning)
        habit.timing = .both
        XCTAssertEqual(habit.timesPerDay, 2)
        habit.timing = .evening
        XCTAssertEqual(habit.timesPerDay, 1)
        let data = try JSONEncoder().encode(habit)
        var json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        json.removeValue(forKey: "partOfDay")
        let legacy = try JSONDecoder().decode(Habit.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(legacy.timing, .morning)
    }
}

final class AgendaTests: XCTestCase {
    let today = LocalDate(2026, 12, 19)

    func testItemsFilterAndSort() throws {
        var planner = Planner()
        let me = UUID(), partner = UUID()
        var morning = Habit(name: "Protažení", emoji: "🧘", colorHex: "#000000", recurrence: .everyDay(from: today))
        morning.timing = .morning
        var evening = Habit(name: "Čtení", emoji: "📚", colorHex: "#000000", recurrence: .everyDay(from: today))
        evening.timing = .evening
        planner.addHabit(morning)
        planner.addHabit(evening)
        planner.addTask(TaskItem(kind: .home, title: "Vynést koš", recurrence: ChoreInterval(2, .days).rule(from: today),
                                 assigneeIDs: [partner], isShared: true), date: today, actor: me, today: today)
        planner.addTask(TaskItem(kind: .home, title: "Zalít kytky", recurrence: ChoreInterval(1, .weeks).rule(from: today),
                                 isShared: true), date: today, actor: me, today: today)
        planner.addTask(TaskItem(kind: .reminder, title: "Koupit žárovky", createdBy: me), date: nil, actor: me, today: today)
        planner.addTask(TaskItem(kind: .reminder, title: "Zaplatit fakturu", dueTime: TimeOfDay(9, 0), createdBy: me),
                        date: LocalDate(2026, 12, 17), actor: me, today: today)

        let all = Agenda.items(planner: planner, day: today, today: today)
        XCTAssertEqual(all.count, 6)

        let together = Agenda.sorted(all, by: .together).map(\.title)
        XCTAssertEqual(together.first, "Zaplatit fakturu") // overdue first
        XCTAssertEqual(together[1], "Protažení")           // morning habit
        XCTAssertEqual(together.last, "Čtení")             // evening habit

        let byCategory = Agenda.sorted(all, by: .category, categoryOrder: [.personal, .home, .habit]).map(\.kind)
        XCTAssertEqual(byCategory, [.personal, .personal, .home, .home, .habit, .habit])

        let alphabet = Agenda.sorted(all, by: .alphabet).map(\.title)
        XCTAssertEqual(alphabet, alphabet.sorted { $0.localizedStandardCompare($1) == .orderedAscending })

        // The partner sees their chore and the one for anyone, but not my reminders or my habits.
        let partnerItems = Agenda.items(planner: planner, day: today, today: today, member: partner, currentUser: me)
        XCTAssertEqual(Set(partnerItems.map(\.title)), ["Vynést koš", "Zalít kytky"])

        let onlyHome = Agenda.items(planner: planner, day: today, today: today, kinds: [.home])
        XCTAssertEqual(onlyHome.count, 2)
    }

    /// Household items in the widget show their room's icon.
    func testHomeItemsCarryRoomIcon() {
        var planner = Planner()
        let kitchen = Room(name: "Kuchyň", symbolName: "fork.knife", colorHex: "#F59E0B", sortIndex: 0)
        planner.addTask(TaskItem(kind: .home, title: "Vytřít", roomID: kitchen.id, isShared: true),
                        date: today, actor: nil, today: today)
        planner.addTask(TaskItem(kind: .home, title: "Bez místnosti", isShared: true), date: today, actor: nil, today: today)
        planner.addTask(TaskItem(kind: .reminder, title: "Dopis"), date: nil, actor: nil, today: today)
        let items = Agenda.items(planner: planner, day: today, today: today, rooms: [kitchen])
        let byTitle = Dictionary(uniqueKeysWithValues: items.map { ($0.title, $0) })
        XCTAssertEqual(byTitle["Vytřít"]?.icon, "sf:fork.knife")
        XCTAssertEqual(byTitle["Vytřít"]?.colorHex, "#F59E0B")
        XCTAssertNil(byTitle["Bez místnosti"]?.icon)
        XCTAssertNil(byTitle["Dopis"]?.icon)
    }

    func testStateRoundTrip() throws {
        let sample = SampleData.make(today: today)
        let state = NemoState(planner: sample.planner, household: sample.household, members: sample.members,
                              rooms: sample.rooms, categories: sample.categories, notificationSettings: NotificationSettings())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("nemo-test-\(UUID()).json")
        try NemoStorage.save(state, to: url)
        let loaded = try XCTUnwrap(NemoStorage.load(from: url))
        XCTAssertEqual(loaded.members, sample.members)
        XCTAssertEqual(loaded.planner.habits.count, sample.planner.habits.count)
    }
}

final class StoredRecordTests: XCTestCase {
    let today = LocalDate(2026, 12, 19)

    private func sampleState() -> NemoState {
        let s = SampleData.make(today: today)
        return NemoState(planner: s.planner, household: s.household, members: s.members, rooms: s.rooms,
                         categories: s.categories, notificationSettings: NotificationSettings())
    }

    func testRoundTripKeepsEverything() throws {
        var state = sampleState()
        state.planner.addTask(TaskItem(kind: .home, title: "Okna", recurrence: ChoreInterval(1, .months).rule(from: today),
                                       isShared: true), date: today, actor: nil, today: today)
        let records = try RecordCodec.records(from: state)
        let back = try XCTUnwrap(RecordCodec.state(from: records))
        XCTAssertEqual(back.skipped, 0)
        XCTAssertEqual(Set(back.state.planner.tasks.map(\.id)), Set(state.planner.tasks.map(\.id)))
        XCTAssertEqual(back.state.planner.occurrences.count, state.planner.occurrences.count)
        XCTAssertEqual(back.state.planner.habitCompletions.count, state.planner.habitCompletions.count)
        XCTAssertEqual(back.state.members, state.members)
        XCTAssertEqual(back.state.household, state.household)
        XCTAssertEqual(back.state.planner.habits.map(\.id), state.planner.habits.sorted { $0.sortIndex < $1.sortIndex }.map(\.id))
    }

    func testSharingFlags() throws {
        var state = sampleState()
        let chore = TaskItem(kind: .home, title: "Koš", recurrence: ChoreInterval(2, .days).rule(from: today), isShared: true)
        let mine = TaskItem(kind: .reminder, title: "Dárek")
        state.planner.addTask(chore, date: today, actor: nil, today: today)
        state.planner.addTask(mine, date: nil, actor: nil, today: today)
        let records = try RecordCodec.records(from: state)
        XCTAssertTrue(records.first { $0.id == chore.id }!.isShared)
        XCTAssertFalse(records.first { $0.id == mine.id }!.isShared)
        XCTAssertTrue(records.filter { $0.kind == .habit }.allSatisfy { !$0.isShared })
        XCTAssertTrue(records.filter { $0.kind == .member }.allSatisfy(\.isShared))
        let choreOcc = state.planner.occurrences.first { $0.taskID == chore.id }!
        XCTAssertTrue(records.first { $0.id == choreOcc.id }!.isShared)
    }

    func testChangesOnlyTouchWhatChanged() throws {
        var state = sampleState()
        let before = try RecordCodec.records(from: state)
        XCTAssertTrue(RecordCodec.changes(from: before, to: before).isEmpty)

        let habit = state.planner.habits[0]
        state.planner.setHabit(habit.id, on: today, status: .done)
        state.planner.habits[1].name = "Jiný název"
        let removed = state.rooms.removeLast()
        let after = try RecordCodec.records(from: state)
        let changes = RecordCodec.changes(from: before, to: after)
        XCTAssertEqual(Set(changes.upserts.map(\.kind)), [.habitCompletion, .habit])
        XCTAssertEqual(changes.upserts.filter { $0.kind == .habit }.count, 1)
        XCTAssertEqual(changes.deletions.map(\.id), [removed.id])
    }

    func testDamagedRecordIsSkippedNotFatal() throws {
        var records = try RecordCodec.records(from: sampleState())
        records.append(StoredRecord(id: UUID(), kind: .task, isShared: true, payload: Data("{oops".utf8)))
        let back = try XCTUnwrap(RecordCodec.state(from: records))
        XCTAssertEqual(back.skipped, 1)
    }
}

final class Phase4Tests: XCTestCase {
    let today = LocalDate(2026, 12, 19)

    private func sampleState() -> NemoState {
        let s = SampleData.make(today: today)
        return NemoState(planner: s.planner, household: s.household, members: s.members, rooms: s.rooms,
                         categories: s.categories, notificationSettings: NotificationSettings())
    }

    /// The database returns rows in any order; the state must come back the same every time.
    func testOrderSurvivesShuffledRecords() throws {
        var state = sampleState()
        state.categories = [
            Category(name: "Zahrada", colorHex: "#00AA00", symbolName: "leaf", scope: .task),
            Category(name: "Auto", colorHex: "#0000AA", symbolName: "car", scope: .task),
            Category(name: "Mazlíčci", colorHex: "#AA0000", symbolName: "pawprint", scope: .task),
        ]
        let records = try RecordCodec.records(from: state)
        let first = try XCTUnwrap(RecordCodec.state(from: records.shuffled())).state
        let second = try XCTUnwrap(RecordCodec.state(from: records.reversed())).state
        // Categories keep the order the user set (not alphabetical), and come back clean.
        XCTAssertEqual(first.categories, state.categories)
        XCTAssertEqual(second.categories, state.categories)
        // Members: owner first, then by name – the same on every load.
        XCTAssertEqual(first.members, second.members)
        XCTAssertEqual(first.members.first?.role, .owner)
        // Round trip again: no changes to write.
        XCTAssertTrue(RecordCodec.changes(from: records, to: try RecordCodec.records(from: first)).isEmpty)
    }

    /// Each iPhone has its own "já": the shared data can't say who holds the phone.
    func testDeviceMemberChoice() {
        var state = sampleState()
        let matej = HouseholdMember(displayName: "Matěj", avatarEmoji: "🐳", colorHex: "#60A5FA")
        state.members.append(matej)
        let flagged = state.members.first(where: \.isCurrentUser)
        // Nothing chosen yet: the old flag (migration), else the first member.
        XCTAssertEqual(state.member(forDevice: nil)?.id, flagged?.id)
        // Chosen on this device wins over the shared flag.
        XCTAssertEqual(state.member(forDevice: matej.id)?.id, matej.id)
        XCTAssertTrue(state.knowsDeviceMember(matej.id))
        // A member of another household (before joining) isn't known: the app asks "Kdo jsi?".
        XCTAssertFalse(state.knowsDeviceMember(UUID()))
        XCTAssertFalse(state.knowsDeviceMember(nil))
    }
}

final class FrequencyAdvisorTests: XCTestCase {
    let today = LocalDate(2026, 12, 19)

    private func planner(every interval: ChoreInterval, history: [(scheduledDaysAgo: Int, status: OccurrenceStatus,
                                                                    doneDaysAgo: Int?, postponed: Int)]) -> (Planner, UUID) {
        let task = TaskItem(kind: .home, title: "Vytřít podlahu", recurrence: interval.rule(from: today.adding(days: -80)),
                            isShared: true)
        let occs = history.map { h in
            TaskOccurrence(id: UUID(), taskID: task.id, scheduledDate: today.adding(days: -h.scheduledDaysAgo),
                           status: h.status,
                           closedAt: h.doneDaysAgo.map { today.adding(days: -$0).startOfDay().addingTimeInterval(3600 * 12) },
                           postponeCount: h.postponed, titleSnapshot: task.title)
        }
        return (Planner(tasks: [task], occurrences: occs, events: [], habits: [], habitCompletions: []), task.id)
    }

    func testOftenPostponedWeeklyChoreGetsLongerInterval() throws {
        // Weekly, but really done about every two weeks.
        let (p, id) = planner(every: ChoreInterval(1, .weeks), history: [
            (70, .done, 63, 2), (56, .done, 49, 1), (42, .skipped, nil, 0), (28, .done, 21, 3), (14, .done, 7, 1),
        ])
        let suggestion = try XCTUnwrap(FrequencyAdvisor.suggestions(planner: p, today: today).first)
        XCTAssertEqual(suggestion.taskID, id)
        XCTAssertEqual(suggestion.current, ChoreInterval(1, .weeks))
        XCTAssertEqual(suggestion.suggested, ChoreInterval(2, .weeks))
        XCTAssertEqual(suggestion.delayedCount, 5)
        // Dismissed stays dismissed for the same interval.
        XCTAssertTrue(FrequencyAdvisor.suggestions(planner: p, today: today, dismissed: [suggestion.key]).isEmpty)
    }

    func testOnTimeChoreGetsNoSuggestion() {
        let (p, _) = planner(every: ChoreInterval(1, .weeks), history: [
            (35, .done, 35, 0), (28, .done, 27, 0), (21, .done, 21, 0), (14, .done, 14, 0), (7, .done, 6, 0),
        ])
        XCTAssertTrue(FrequencyAdvisor.suggestions(planner: p, today: today).isEmpty)
    }

    func testOneBadWeekIsNotAPattern() {
        let (p, _) = planner(every: ChoreInterval(1, .weeks), history: [
            (35, .done, 35, 0), (28, .skipped, nil, 0), (21, .done, 14, 2), (14, .done, 14, 0), (7, .done, 7, 0),
        ])
        XCTAssertTrue(FrequencyAdvisor.suggestions(planner: p, today: today).isEmpty)
    }

    func testFriendlyIntervals() {
        XCTAssertEqual(FrequencyAdvisor.interval(forDays: 3), ChoreInterval(3, .days))
        XCTAssertEqual(FrequencyAdvisor.interval(forDays: 15), ChoreInterval(2, .weeks))
        XCTAssertEqual(FrequencyAdvisor.interval(forDays: 65), ChoreInterval(2, .months))
        XCTAssertEqual(FrequencyAdvisor.interval(forDays: 400), ChoreInterval(1, .years))
    }
}
