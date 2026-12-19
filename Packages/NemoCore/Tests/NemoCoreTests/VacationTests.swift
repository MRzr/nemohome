import XCTest
@testable import NemoCore

final class VacationTests: XCTestCase {
    let today = LocalDate(2026, 12, 19)

    func testVacationKeepsStatsAndMovesChores() throws {
        var planner = Planner()
        let me = UUID()
        let habit = Habit(name: "Čtení", emoji: "📚", colorHex: "#9B7BE0", recurrence: .everyDay(from: today.adding(days: -10)))
        planner.addHabit(habit)
        for d in 1...3 { planner.setHabit(habit.id, on: today.adding(days: -d), status: .done) }
        planner.addTask(TaskItem(kind: .home, title: "Vynést koš", recurrence: ChoreInterval(2, .days).rule(from: today.adding(days: 1)),
                                 isShared: true), date: nil, actor: me, today: today)
        planner.addTask(TaskItem(kind: .home, title: "Okna", recurrence: ChoreInterval(1, .months).rule(from: today.adding(days: 20)),
                                 isShared: true), date: nil, actor: me, today: today)

        let vacation = Vacation(start: today, end: today.adding(days: 6))
        let moved = planner.startVacation(vacation, actor: me)
        XCTAssertEqual(moved, 1)

        // Chore during the vacation waits for the day back, as if planned then (on time, not postponed).
        let trash = planner.liveOccurrences.first { planner.task($0.taskID)?.title == "Vynést koš" && $0.isOpen }!
        XCTAssertEqual(trash.effectiveDate, vacation.returnDay)
        XCTAssertEqual(trash.scheduledDate, vacation.returnDay)
        XCTAssertEqual(trash.postponeCount, 0)
        // The later chore stays.
        XCTAssertEqual(planner.liveOccurrences.first { planner.task($0.taskID)?.title == "Okna" && $0.isOpen }?.effectiveDate,
                       today.adding(days: 20))

        // Habit: vacation days are paused, the streak survives them.
        let back = vacation.returnDay
        planner.setHabit(habit.id, on: back, status: .done)
        let h = planner.habits[0]
        for d in 0..<7 {
            XCTAssertEqual(HabitStats.status(of: h, on: today.adding(days: d), today: back, completions: planner.habitCompletions), .paused)
        }
        let summary = HabitStats.summary(of: h, today: back, completions: planner.habitCompletions)
        XCTAssertEqual(summary.currentStreak, 4)
    }

    func testEndingEarlyAndNoNotifications() {
        var planner = Planner()
        let habit = Habit(name: "Voda", emoji: "💧", colorHex: "#60A5FA", recurrence: .everyDay(from: today.adding(days: -3)))
        planner.addHabit(habit)
        let vacation = Vacation(start: today, end: today.adding(days: 6))
        planner.startVacation(vacation, actor: nil)
        planner.endVacation(vacation, today: today.adding(days: 3))
        XCTAssertEqual(planner.habits[0].pausedRanges, [today...today.adding(days: 2)])

        var cancelled = Planner()
        cancelled.addHabit(habit)
        let future = Vacation(start: today.adding(days: 5), end: today.adding(days: 9))
        cancelled.startVacation(future, actor: nil)
        cancelled.endVacation(future, today: today)
        XCTAssertTrue(cancelled.habits[0].pausedRanges.isEmpty)

        var settings = NotificationSettings()
        settings.vacation = vacation
        let plan = NotificationPlanner.plan(planner: planner, settings: settings, today: today, now: TimeOfDay(6, 0),
                                            memberID: nil, days: 8)
        XCTAssertTrue(plan.allSatisfy { !vacation.contains($0.day) })
    }
}
