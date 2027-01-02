import XCTest
@testable import NemoCore

final class ChoreRotationTests: XCTestCase {
    /// A Monday.
    let monday = LocalDate(2027, 1, 4)
    let bara = UUID(), matej = UUID(), viki = UUID()

    private func chore(_ interval: ChoreInterval, _ people: [UUID]) -> (Planner, UUID) {
        var p = Planner()
        let task = TaskItem(kind: .home, title: "Koupelna", recurrence: interval.rule(from: monday), assigneeIDs: people.reversed(),
                            rotation: ChoreRotation(memberIDs: people, from: monday), isShared: true)
        p.addTask(task, date: monday, actor: bara, today: monday)
        return (p, task.id)
    }

    private func open(_ p: Planner, _ id: UUID) -> TaskOccurrence { p.nextOpenOccurrence(of: id)! }

    private func done(_ p: inout Planner, _ id: UUID, by who: UUID, on day: LocalDate? = nil) throws {
        let occ = open(p, id)
        try p.complete(occ.id, on: day ?? occ.effectiveDate, by: who)
    }

    func testWeeklyChoreAlternates() throws {
        var (p, id) = chore(.init(1, .weeks), [bara, matej])
        for who in [bara, matej, bara, matej] {
            XCTAssertEqual(p.currentTurn(of: id), who)
            try done(&p, id, by: who)
        }
    }

    func testEveryOtherWeekAndEarlyCompletionStillAlternate() throws {
        var (p, id) = chore(.init(2, .weeks), [bara, matej])
        try done(&p, id, by: bara)
        XCTAssertEqual(p.currentTurn(of: id), matej)
        var (q, qid) = chore(.init(1, .weeks), [bara, matej])
        try done(&q, qid, by: bara)
        // Done on Friday for Monday: the next one is planned in the same week as the last, it still changes hands.
        try done(&q, qid, by: matej, on: monday.adding(days: 4))
        XCTAssertEqual(q.currentTurn(of: qid), bara)
    }

    func testFrequentChoreChangesByCalendarWeek() throws {
        var (p, id) = chore(.init(1, .days), [bara, matej])
        for day in 0..<14 {
            XCTAssertEqual(p.currentTurn(of: id), day < 7 ? bara : matej, "day \(day)")
            try done(&p, id, by: p.currentTurn(of: id)!)
        }
        XCTAssertEqual(p.currentTurn(of: id), bara)
    }

    func testSkippingPostponingAndHelpKeepTheTurn() throws {
        var (p, id) = chore(.init(1, .weeks), [bara, matej])
        try p.postpone(open(p, id).id, to: monday.adding(days: 9), by: bara)
        XCTAssertEqual(p.currentTurn(of: id), bara)
        try p.skip(open(p, id).id, on: monday.adding(days: 9), by: bara)
        XCTAssertEqual(p.currentTurn(of: id), bara)
        try done(&p, id, by: matej)
        XCTAssertEqual(p.currentTurn(of: id), bara)
        let occ = open(p, id)
        try done(&p, id, by: bara)
        XCTAssertEqual(p.currentTurn(of: id), matej)
        try p.reopen(occ.id, by: bara)
        XCTAssertEqual(p.currentTurn(of: id), bara)
    }

    func testThreePeopleAndPassing() throws {
        var (p, id) = chore(.init(1, .weeks), [bara, matej, viki])
        XCTAssertEqual(p.nextInTurn(of: id), matej)
        p.passTurn(of: id)
        for who in [matej, viki, bara, matej] {
            XCTAssertEqual(p.currentTurn(of: id), who)
            try done(&p, id, by: who)
        }
    }

    func testProjection() {
        let (p, id) = chore(.init(1, .weeks), [bara, matej])
        XCTAssertEqual(p.assigneeIDs(of: id, projectedOn: monday.adding(days: 7)), [matej])
        XCTAssertEqual(p.assigneeIDs(of: id, projectedOn: monday.adding(days: 14)), [bara])
    }

    func testVacationIsCoveredAndTheTurnWaits() throws {
        var (p, id) = chore(.init(1, .weeks), [bara, matej])
        let v = Vacation(start: monday, end: monday.adding(days: 6), onlyMine: true)
        p.startVacation(v, actor: bara)
        XCTAssertEqual(p.currentTurn(of: id), matej)
        var early = p
        early.endVacation(v, today: monday, actor: bara)
        XCTAssertEqual(early.currentTurn(of: id), bara)
        try done(&p, id, by: matej)
        XCTAssertEqual(p.currentTurn(of: id), bara)
        // Everyone away: the chore moves, the turn stays.
        var (q, qid) = chore(.init(1, .weeks), [bara, matej])
        q.startVacation(Vacation(start: monday, end: monday.adding(days: 6)), actor: matej)
        XCTAssertEqual(q.currentTurn(of: qid), bara)
        XCTAssertEqual(open(q, qid).effectiveDate, monday.adding(days: 7))
    }

    func testEditingKeepsOrRestartsTheTurn() throws {
        var (p, id) = chore(.init(1, .weeks), [bara, matej])
        try done(&p, id, by: bara)
        var task = p.task(id)!
        task.recurrence = ChoreInterval(3, .days).rule(from: monday.adding(days: 8))
        try p.updateTask(task, today: monday.adding(days: 1), by: bara)
        XCTAssertEqual(p.currentTurn(of: id), matej)
        task = p.task(id)!
        task.rotation = ChoreRotation(memberIDs: [bara, matej], from: monday)
        try p.updateTask(task, today: monday.adding(days: 1), by: bara)
        XCTAssertEqual(p.currentTurn(of: id), bara)
        // An older app left only one person on it: no more turns.
        p.tasks[0].assigneeIDs = [matej]
        XCTAssertFalse(p.tasks[0].isRotating)
        XCTAssertEqual(p.assigneeIDs(for: open(p, id)), [matej])
    }

    func testListsShowOnlyWhoIsUp() {
        let (p, _) = chore(.init(1, .weeks), [bara, matej])
        XCTAssertEqual(Agenda.items(planner: p, day: monday, today: monday, member: bara).count, 1)
        XCTAssertEqual(Agenda.items(planner: p, day: monday, today: monday, member: matej).count, 0)
        XCTAssertEqual(DailySummary.build(planner: p, today: monday, memberID: matej).homeTotal, 0)
    }

    func testStoredNextToTheChore() throws {
        let (p, id) = chore(.init(1, .weeks), [bara, matej])
        let state = NemoState(planner: p, household: Household(name: "D", ownerMemberID: bara), members: [], rooms: [],
                              categories: [], notificationSettings: NotificationSettings())
        let records = try RecordCodec.records(from: state)
        let task = try XCTUnwrap(records.first { $0.kind == .task })
        XCTAssertFalse(String(decoding: task.payload, as: UTF8.self).contains("rotation"))
        XCTAssertEqual(records.first { $0.kind == .choreRotation }?.isShared, true)
        XCTAssertEqual(RecordCodec.state(from: records)?.state.planner.tasks, p.tasks)
        XCTAssertEqual(try JSONDecoder().decode(NemoState.self, from: JSONEncoder().encode(state)).planner.tasks, p.tasks)
        // iCloud delivered the rotation before the chore: it waits.
        let early = records.filter { $0.kind != .task }
        let partial = try RecordCodec.records(from: XCTUnwrap(RecordCodec.state(from: early)).state)
        XCTAssertTrue(RecordCodec.changes(from: early, to: partial).deletions.isEmpty)
        // Turned off: only the rotation goes.
        var off = state
        off.planner.tasks[0].rotation = nil
        XCTAssertEqual(RecordCodec.changes(from: records, to: try RecordCodec.records(from: off)).deletions.map(\.id), [id])
    }
}
