import XCTest
@testable import NemoCore

final class AquariumTests: XCTestCase {
    private let me = UUID()
    private let today = LocalDate(2026, 12, 19)

    func testEmptyAquariumHasGoals() {
        let state = Aquarium.build(planner: Planner(), memberID: me, today: today)
        XCTAssertTrue(state.plants.isEmpty)
        XCTAssertTrue(state.friends.isEmpty)
        XCTAssertEqual(state.level, 1)
        XCTAssertEqual(state.next.first?.remaining, 5)
    }

    func testItGrowsWithChoresAndHabits() throws {
        var planner = Planner()
        let start = today.adding(days: -11)
        planner.addHabit(Habit(name: "Voda", emoji: "💧", colorHex: "#000000", recurrence: .everyDay(from: start)))
        let habit = planner.habits[0].id
        for day in start.through(today) {
            try planner.setHabit(habit, on: day, status: .done, now: day.at(hour: 9, minute: 0))
        }
        for i in 0..<6 {
            let id = UUID()
            planner.addTask(TaskItem(id: id, kind: .home, title: "Úkol \(i)"), date: today, actor: me, today: today)
            let occ = planner.occurrences.first { $0.taskID == id }!
            _ = try planner.complete(occ.id, on: today, by: me)
        }
        let state = Aquarium.build(planner: planner, memberID: me, today: today)
        XCTAssertEqual(state.plants.count, 1)
        XCTAssertEqual(state.friends.map(\.emoji), ["🐟"])
        XCTAssertGreaterThan(state.liveliness, 0)
        XCTAssertTrue(state.treasures.contains("⭐️"))
        XCTAssertGreaterThan(state.level, 3)
    }
}
