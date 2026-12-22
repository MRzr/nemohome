import XCTest
@testable import NemoCore

final class DatedReminderTests: XCTestCase {
    let today = LocalDate(2026, 12, 22)

    func testReminderOnADayShowsThatDayOnly() throws {
        var p = Planner()
        let task = TaskItem(kind: .reminder, title: "Zavolat babičce")
        let occ = try XCTUnwrap(p.addTask(task, date: today.adding(days: 3), actor: nil, today: today))
        XCTAssertFalse(occ.isUndated)
        XCTAssertTrue(Agenda.items(planner: p, day: today, today: today).isEmpty)
        let later = today.adding(days: 3)
        XCTAssertEqual(Agenda.items(planner: p, day: later, today: later).map(\.title), ["Zavolat babičce"])
    }

    func testSetDateDoesNotCountAsPostponed() throws {
        var p = Planner()
        let occ = try XCTUnwrap(p.addTask(TaskItem(kind: .reminder, title: "Dárek"), date: nil, actor: nil, today: today))
        XCTAssertTrue(occ.isUndated)
        try p.setDate(occ.id, to: today.adding(days: 2), by: nil)
        try p.setDate(occ.id, to: today.adding(days: 5), by: nil)
        let moved = try XCTUnwrap(p.occurrences.first { $0.id == occ.id })
        XCTAssertFalse(moved.isUndated)
        XCTAssertEqual(moved.effectiveDate, today.adding(days: 5))
        XCTAssertEqual(moved.postponeCount, 0)
    }

    func testPastReminderStaysWithoutDateNotOverdue() throws {
        var p = Planner()
        let start = today.adding(days: -3)
        let reminder = try XCTUnwrap(p.addTask(TaskItem(kind: .reminder, title: "Vrátit knihu"), date: start, actor: nil, today: start))
        let chore = TaskItem(kind: .home, title: "Vysát", recurrence: ChoreInterval(1, .weeks).rule(from: start))
        p.addTask(chore, date: start, actor: nil, today: start)
        XCTAssertEqual(p.pastDatedReminders(today: today), [reminder.id])
        for id in p.pastDatedReminders(today: today) { try p.removeDate(id, today: today, by: nil) }
        XCTAssertTrue(p.pastDatedReminders(today: today).isEmpty)
        let items = Agenda.items(planner: p, day: today, today: today, kinds: [.personal])
        XCTAssertEqual(items.map(\.title), ["Vrátit knihu"])
        XCTAssertFalse(items[0].isOverdue)
    }
}
