import XCTest
@testable import NemoCore

final class CarryOverTests: XCTestCase {
    let today = LocalDate(2026, 12, 31)
    var yesterday: LocalDate { today.adding(days: -1) }
    var now: Date { today.at(hour: 9, minute: 0) }

    private func habit(_ rule: RecurrenceRule, times: Int = 1) -> Habit {
        Habit(name: "Zálivka", emoji: "🪴", colorHex: "#4CAF50", recurrence: rule, timesPerDay: times)
    }

    func testUndoneHabitMovesToTodayAndLateTickSavesStreak() {
        var planner = Planner()
        let h = habit(.everyDays(2, from: today.adding(days: -3)))   // -3, yesterday, tomorrow
        planner.addHabit(h)
        planner.setHabit(h.id, on: today.adding(days: -3), status: .done, now: today.adding(days: -3).at(hour: 9, minute: 0))

        XCTAssertEqual(planner.habitDay(h, today: today), yesterday)
        XCTAssertTrue(planner.isHabitMovedToToday(h, from: yesterday, today: today))
        let items = Agenda.items(planner: planner, day: today, today: today)
        XCTAssertEqual(items.map(\.isDone), [false])
        XCTAssertEqual(DailySummary.build(planner: planner, today: today, memberID: nil).remaining, 1)

        // Ticked off today: recorded on its day, still on Today as done, gone tomorrow.
        planner.setHabit(h.id, on: yesterday, status: .done, now: now)
        XCTAssertEqual(planner.habitDay(h, today: today), yesterday)
        XCTAssertEqual(Agenda.items(planner: planner, day: today, today: today).map(\.isDone), [true])
        XCTAssertFalse(planner.isHabitMovedToToday(h, from: yesterday, today: today))
        XCTAssertEqual(HabitStats.summary(of: h, today: today, completions: planner.habitCompletions).currentStreak, 2)
        XCTAssertEqual(planner.habitDay(h, today: today.adding(days: 1)), today.adding(days: 1))
    }

    func testDailyHabitIsListedOnce() {
        var planner = Planner()
        let h = habit(.everyDay(from: today.adding(days: -5)))
        planner.addHabit(h)
        XCTAssertEqual(planner.habitDay(h, today: today), today)
        XCTAssertFalse(planner.isHabitMovedToToday(h, from: yesterday, today: today))
        XCTAssertEqual(Agenda.items(planner: planner, day: today, today: today).count, 1)
    }

    func testClosedPausedOrDoneHabitsDoNotMove() {
        let rule = RecurrenceRule.everyDays(3, from: yesterday)
        func day(_ change: (inout Planner, UUID) -> Void) -> LocalDate? {
            var planner = Planner()
            let h = habit(rule)
            planner.addHabit(h)
            change(&planner, h.id)
            return planner.habitDay(planner.habits[0], today: today)
        }
        let before = yesterday.at(hour: 20, minute: 0)
        XCTAssertEqual(day { _, _ in }, yesterday)
        XCTAssertNil(day { $0.setHabit($1, on: self.yesterday, status: .done, now: before) })
        XCTAssertNil(day { $0.setHabit($1, on: self.yesterday, status: .skipped, now: before) })
        XCTAssertNil(day { $0.setHabit($1, on: self.yesterday, status: .missed, now: before) })
        XCTAssertNil(day { $0.pauseHabit($1, from: self.today) })
    }

    func testHalfDoneHabitMovesWithItsProgress() {
        var planner = Planner()
        let h = habit(.everyDays(3, from: yesterday), times: 2)
        planner.addHabit(h)
        planner.setHabit(h.id, on: yesterday, slot: 0, status: .done, now: yesterday.at(hour: 7, minute: 0))
        let item = Agenda.items(planner: planner, day: today, today: today).first
        XCTAssertEqual(item?.progress, "1/2")
        XCTAssertEqual(item?.isDone, false)
    }

    func testUndoneChoreIsOnTodayAndStaysThereWhenDone() throws {
        var planner = Planner()
        let chore = TaskItem(kind: .home, title: "Vysát", recurrence: .everyDays(7, from: yesterday))
        let occ = try XCTUnwrap(planner.addTask(chore, date: nil, actor: nil, now: now, today: yesterday))
        XCTAssertEqual(planner.shownOccurrences(on: today, today: today).map(\.id), [occ.id])
        XCTAssertTrue(planner.shownOccurrences(on: yesterday, today: today).isEmpty)
        // The original day is kept in the data.
        XCTAssertEqual(planner.occurrence(occ.id)?.effectiveDate, yesterday)

        _ = try planner.complete(occ.id, on: today, by: nil, now: now)
        XCTAssertEqual(planner.shownOccurrences(on: today, today: today).map(\.id), [occ.id])
        XCTAssertTrue(planner.shownOccurrences(on: yesterday, today: today).isEmpty)
        // Undone again: back among today's open ones.
        try planner.reopen(occ.id, by: nil, now: now)
        XCTAssertEqual(planner.shownOccurrences(on: today, today: today).map(\.isOpen), [true])
    }

    func testUndatedReminderIsListedOnce() {
        var planner = Planner()
        planner.addTask(TaskItem(kind: .reminder, title: "Zavolat"), date: nil, actor: nil, now: now, today: yesterday)
        XCTAssertEqual(planner.shownOccurrences(on: today, today: today).count, 1)
        XCTAssertTrue(planner.shownOccurrences(on: yesterday, today: today).isEmpty)
    }
}
