import XCTest
@testable import NemoCore

final class CleanerTaskTests: XCTestCase {
    private func at(_ s: Double) -> Date { Date(timeIntervalSinceReferenceDate: s) }

    func testListAndCopy() {
        var list: [CleanerTask] = []
        list.add(" Umýt okna ", at: at(1))
        list.add("Vyčistit troubu", at: at(2))
        list.add("umýt okna", at: at(3))
        list.add("  ", at: at(4))
        XCTAssertEqual(list.copyText, "• Umýt okna\n• Vyčistit troubu")

        list.markDone(list[0].id, at: at(5))
        XCTAssertEqual(list.copyText, "• Vyčistit troubu")
        XCTAssertEqual(list.done.map(\.title), ["Umýt okna"])

        // Typed again: the ticked-off one comes back, at the end.
        list.add("Umýt okna", at: at(6))
        XCTAssertEqual(list.open.map(\.title), ["Vyčistit troubu", "Umýt okna"])
        XCTAssertEqual(list.count, 2)

        list.markAllDone(at: at(7))
        XCTAssertEqual(list.copyText, "")
        list.putBack(list[0].id, at: at(8))
        XCTAssertEqual(list.copyText, "• Vyčistit troubu")
    }

    func testCopyEmptiesTheListAndUndo() {
        var list: [CleanerTask] = []
        for (i, title) in ["Okna", "Trouba", "Prach"].enumerated() { list.add(title, at: at(Double(i))) }
        list.markDone(list[1].id, at: at(5))
        let removed = list.removeOpen()
        XCTAssertEqual(removed.map(\.title), ["Okna", "Prach"])
        XCTAssertEqual(list.map(\.title), ["Trouba"])
        list.add("Balkon", at: at(6))
        list.restore(removed)
        list.restore(removed)
        XCTAssertEqual(list.open.map(\.title), ["Okna", "Prach", "Balkon"])
        XCTAssertEqual(list.count, 4)
    }

    func testStoredSharedAndApartFromChores() throws {
        let sample = SampleData.make(today: LocalDate(2026, 12, 31))
        var state = NemoState(planner: sample.planner, household: sample.household, members: sample.members,
                              rooms: sample.rooms, categories: sample.categories,
                              notificationSettings: NotificationSettings())
        let before = try RecordCodec.records(from: state)
        state.cleanerTasks = [CleanerTask(title: "Umýt okna", addedAt: at(1)),
                              CleanerTask(title: "Vytřít balkon", addedAt: at(2), doneAt: at(3))]
        let records = try RecordCodec.records(from: state)
        // Only its own shared records are written: no chores, occurrences or history.
        let changes = RecordCodec.changes(from: before, to: records)
        XCTAssertEqual(changes.upserts.map(\.kind), [.cleanerTask, .cleanerTask])
        XCTAssertTrue(changes.upserts.allSatisfy(\.isShared))
        XCTAssertTrue(changes.deletions.isEmpty)
        XCTAssertEqual(RecordCodec.state(from: records.reversed())?.state.cleanerTasks, state.cleanerTasks)

        let json = try JSONEncoder().encode(state)
        XCTAssertEqual(try JSONDecoder().decode(NemoState.self, from: json).cleanerTasks, state.cleanerTasks)
        // A backup from before 0.29 has no such key.
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: json) as? [String: Any])
        old["cleanerTasks"] = nil
        let decoded = try JSONDecoder().decode(NemoState.self, from: JSONSerialization.data(withJSONObject: old))
        XCTAssertEqual(decoded.cleanerTasks, [])
    }
}
