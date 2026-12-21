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

    func testSkippingCostsAQuarterOfNotDoing() throws {
        func health(skip: Bool, challenge: Bool = true) throws -> Double {
            let room = UUID()
            var planner = Planner()
            let start = today.adding(days: -10)
            planner.addHabit(Habit(name: "Voda", emoji: "💧", colorHex: "#000000", recurrence: .everyDay(from: start)))
            for day in start.through(today) {
                planner.setHabit(planner.habits[0].id, on: day, status: .done, now: day.at(hour: 9, minute: 0))
            }
            for i in 0..<4 {
                let id = UUID()
                planner.addTask(TaskItem(id: id, kind: .home, title: "Úkol \(i)", roomID: room), date: today.adding(days: -3),
                                actor: me, today: today.adding(days: -3))
                if skip {
                    let occ = planner.occurrences.first { $0.taskID == id }!
                    _ = try planner.skip(occ.id, on: today.adding(days: -3), by: me, now: today.adding(days: -3).at(hour: 10, minute: 0))
                }
            }
            return Aquarium.build(planner: planner, memberID: me, today: today,
                                  challengeRoomIDs: challenge ? [room] : []).health
        }
        let full = Aquarium.build(planner: { var p = Planner()
            let start = today.adding(days: -10)
            p.addHabit(Habit(name: "Voda", emoji: "💧", colorHex: "#000000", recurrence: .everyDay(from: start)))
            for day in start.through(today) { p.setHabit(p.habits[0].id, on: day, status: .done, now: day.at(hour: 9, minute: 0)) }
            return p }(), memberID: me, today: today).health
        let skipped = try health(skip: true), missed = try health(skip: false)
        XCTAssertEqual(full - missed, 4 * Aquarium.missedChorePenalty, accuracy: 0.001)
        XCTAssertEqual(full - skipped, 4 * Aquarium.missedChorePenalty * Aquarium.skipShare, accuracy: 0.001)
        // An ordinary household chore skipped as "not needed now" doesn't hurt at all.
        XCTAssertEqual(try health(skip: true, challenge: false), full, accuracy: 0.001)
    }

    func testChoreCloudsOnlyAfterLyingUndoneForDays() {
        func health(overdue days: Int) -> Double {
            var planner = Planner()
            let start = today.adding(days: -10)
            planner.addHabit(Habit(name: "Voda", emoji: "💧", colorHex: "#000000", recurrence: .everyDay(from: start)))
            for day in start.through(today) {
                planner.setHabit(planner.habits[0].id, on: day, status: .done, now: day.at(hour: 9, minute: 0))
            }
            planner.addTask(TaskItem(id: UUID(), kind: .home, title: "Vytřít"), date: today.adding(days: -days),
                            actor: me, today: today.adding(days: -days))
            return Aquarium.build(planner: planner, memberID: me, today: today).health
        }
        XCTAssertEqual(health(overdue: 1), health(overdue: 2), accuracy: 0.001)
        XCTAssertEqual(health(overdue: 2) - health(overdue: 3), Aquarium.missedChorePenalty, accuracy: 0.001)
    }

    func testCompletedChallengeGivesBonus() {
        let christmas = SeasonalChallenge.byID("christmas")!
        let state = Aquarium.build(planner: Planner(), memberID: me, today: today, completedChallenges: [christmas])
        XCTAssertEqual(state.plants.count, Aquarium.challengeBonus / Aquarium.homePerPlant)
        XCTAssertTrue(state.treasures.contains("🎄"))
    }
}
