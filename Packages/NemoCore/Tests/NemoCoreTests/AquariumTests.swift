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

    func testNeglectClouds() throws {
        var planner = Planner()
        let start = today.adding(days: -20)
        planner.addHabit(Habit(name: "Voda", emoji: "💧", colorHex: "#000000", recurrence: .everyDay(from: start)))
        let habit = planner.habits[0].id
        for day in start.through(today.adding(days: -6)) {
            planner.setHabit(habit, on: day, status: .done, now: day.at(hour: 9, minute: 0))
        }
        let neglected = Aquarium.build(planner: planner, memberID: me, today: today)
        XCTAssertEqual(neglected.daysIdle, 6)
        XCTAssertEqual(neglected.mood, .murky)
        XCTAssertEqual(neglected.friends.count, 1, "earned friends stay in the collection")
        XCTAssertEqual(neglected.next.first?.title, "🫧 Vyčistit vodu")

        planner.setHabit(habit, on: today, status: .done, now: today.at(hour: 9, minute: 0))
        let cared = Aquarium.build(planner: planner, memberID: me, today: today)
        XCTAssertEqual(cared.daysIdle, 0)
        XCTAssertGreaterThan(cared.health, neglected.health)
    }

    func testNewUserIsNotPunished() {
        XCTAssertEqual(Aquarium.build(planner: Planner(), memberID: me, today: today).mood, .sparkling)
    }

    func testVacationDaysAreNotNeglect() {
        var planner = Planner()
        let start = today.adding(days: -20)
        planner.addHabit(Habit(name: "Voda", emoji: "💧", colorHex: "#000000", recurrence: .everyDay(from: start)))
        planner.setHabit(planner.habits[0].id, on: today.adding(days: -6), status: .done)
        let away = Vacation(start: today.adding(days: -5), end: today)
        XCTAssertEqual(Aquarium.build(planner: planner, memberID: me, today: today, vacation: away).daysIdle, 0)
    }
}
