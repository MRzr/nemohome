import XCTest
@testable import NemoCore

final class LostChoresTests: XCTestCase {
    func testChoresTrashedTogetherAreFoundButSingleDeletesAreNot() throws {
        let kitchen = UUID(), gone = UUID()
        let today = LocalDate.today()
        var planner = Planner()
        var ids: [UUID] = []
        for i in 0..<5 {
            let task = TaskItem(id: UUID(), kind: .home, title: "Úkol \(i)", roomID: kitchen)
            planner.addTask(task, date: today, actor: nil, today: today)
            ids.append(task.id)
        }
        let single = TaskItem(id: UUID(), kind: .home, title: "Smazaný ručně", roomID: kitchen)
        planner.addTask(single, date: today, actor: nil, today: today)
        let reminder = TaskItem(id: UUID(), kind: .reminder, title: "Připomínka")
        planner.addTask(reminder, date: nil, actor: nil, today: today)
        let inDeletedRoom = TaskItem(id: UUID(), kind: .home, title: "Z místnosti", roomID: gone)
        planner.addTask(inDeletedRoom, date: today, actor: nil, today: today)

        let burst = Date()
        for (i, id) in ids.enumerated() { try planner.deleteTask(id, now: burst.addingTimeInterval(Double(i) * 0.01)) }
        try planner.deleteTask(reminder.id, now: burst)
        try planner.deleteTask(inDeletedRoom.id, now: burst)
        try planner.deleteTask(single.id, now: burst.addingTimeInterval(-3600))

        let found = Set(planner.massDeletedHomeTasks(existingRooms: [kitchen], now: burst.addingTimeInterval(60)))
        XCTAssertEqual(found, Set(ids))
        // Old deletions are left alone.
        XCTAssertTrue(planner.massDeletedHomeTasks(existingRooms: [kitchen], now: burst.addingTimeInterval(8 * 86_400)).isEmpty)
    }
}
