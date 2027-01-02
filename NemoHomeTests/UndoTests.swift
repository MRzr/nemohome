import XCTest
import NemoCore
@testable import NEMO_home

/// "Zpět" on the toast, through the whole way: the app's store, the database and its change notices.
@MainActor
final class UndoTests: XCTestCase {
    private var url: URL!

    override func setUp() async throws {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("nemo-undo-\(UUID()).sqlite")
    }

    override func tearDown() async throws {
        let shared = url.deletingPathExtension().lastPathComponent + "-shared.sqlite"
        for name in [url.lastPathComponent, shared] {
            for suffix in ["", "-shm", "-wal"] {
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent().appendingPathComponent(name + suffix))
            }
        }
    }

    private struct Case {
        let name: String
        let task: UUID
        let act: (AppStore, TaskOccurrence) -> Void
    }

    func testUndoBringsEverythingBack() async throws {
        let database = try XCTUnwrap(CoreDataStore.open(at: url))
        let store = AppStore(inMemory: true, testDatabase: database)
        let today = store.today
        let partner = try XCTUnwrap(store.activeMembers.first { $0.id != store.me.id })

        func reminder(_ title: String, time: TimeOfDay?, date: LocalDate?) -> UUID {
            let task = TaskItem(kind: .reminder, title: title, dueTime: time)
            store.addTask(task, date: date)
            return task.id
        }
        let plain = reminder("Bez data", time: nil, date: nil)
        let timed = reminder("Bez data s hodinou", time: TimeOfDay(10, 0), date: nil)
        let dated = reminder("S datem", time: nil, date: today)
        let chore = TaskItem(kind: .home, title: "Koupelna", recurrence: ChoreInterval(1, .weeks).rule(from: today),
                             assigneeIDs: [store.me.id, partner.id],
                             rotation: ChoreRotation(memberIDs: [store.me.id, partner.id], from: today), isShared: true)
        store.addTask(chore, date: today)

        var cases: [Case] = []
        for (name, id) in [("plain", plain), ("timed", timed), ("dated", dated), ("chore", chore.id)] {
            cases.append(Case(name: "\(name) postponed", task: id) { $0.postpone($1, to: today.adding(days: 7)) })
            cases.append(Case(name: "\(name) to tomorrow", task: id) { $0.postponeToTomorrow($1) })
            cases.append(Case(name: "\(name) ticked off", task: id) { $0.complete($1, by: $0.me.id) })
            cases.append(Case(name: "\(name) skipped", task: id) { $0.skip($1) })
        }
        for (name, id) in [("plain", plain), ("timed", timed)] {
            cases.append(Case(name: "\(name) given a day", task: id) { $0.setDate($1, to: today.adding(days: 3)) })
            // The same change twice in a row (a double tap with the row still on screen).
            cases.append(Case(name: "\(name) postponed twice", task: id) {
                $0.postpone($1, to: today.adding(days: 7))
                $0.postpone($1, to: today.adding(days: 7))
            })
        }
        cases.append(Case(name: "turn passed", task: chore.id) { store, _ in store.passTurn(chore.id) })

        for test in cases {
            let occ = try XCTUnwrap(store.planner.nextOpenOccurrence(of: test.task), test.name)
            let tasks = Set(store.planner.tasks), occurrences = Set(store.planner.occurrences), events = Set(store.planner.events)
            test.act(store, occ)
            XCTAssertTrue(tasks != Set(store.planner.tasks) || occurrences != Set(store.planner.occurrences), "\(test.name): nothing happened")
            // Let the database's notices about the change arrive, as they do before a finger gets to "Zpět".
            try await Task.sleep(for: .milliseconds(150))
            store.undo()
            try await Task.sleep(for: .milliseconds(150))

            XCTAssertEqual(store.planner.occurrence(occ.id), occ, test.name)
            XCTAssertEqual(Set(store.planner.tasks), tasks, test.name)
            XCTAssertEqual(Set(store.planner.occurrences), occurrences, test.name)
            XCTAssertEqual(Set(store.planner.events), events, test.name)
            let stored = try XCTUnwrap(database.loadState()).planner
            XCTAssertEqual(stored.occurrence(occ.id), occ, "\(test.name): database")
            XCTAssertEqual(Set(stored.events), events, "\(test.name): database")
            XCTAssertEqual(store.toast?.message, "Vráceno zpět", test.name)
        }
    }
}
