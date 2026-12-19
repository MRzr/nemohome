import XCTest
@testable import NemoCore

final class SeasonalChallengeTests: XCTestCase {
    func testEasterDates() {
        XCTAssertEqual(SeasonalChallenge.easter(2026), LocalDate(2026, 4, 5))
        XCTAssertEqual(SeasonalChallenge.easter(2027), LocalDate(2027, 3, 28))
        XCTAssertEqual(SeasonalChallenge.easter(2025), LocalDate(2025, 4, 20))
    }

    func testChristmasOfferedInDecember() {
        let today = LocalDate(2026, 12, 1)
        let offer = SeasonalChallenge.offer(on: today, answered: [], existingTitles: [])
        XCTAssertEqual(offer?.id, "christmas")
        XCTAssertEqual(offer?.key(on: today), "christmas-2026")
        let plan = offer!.plan(on: today)
        XCTAssertTrue(plan.allSatisfy { !($0.date < today) && $0.date < LocalDate(2026, 12, 25) })
        XCTAssertEqual(plan.first { $0.chore.title == "Velký úklid před Štědrým dnem" }?.date, LocalDate(2026, 12, 23))
    }

    func testLateStartMovesChoresToToday() {
        let today = LocalDate(2026, 12, 15)
        let plan = SeasonalChallenge.all.first { $0.id == "christmas" }!.plan(on: today)
        XCTAssertEqual(plan.first { $0.chore.title == "Vyčistit troubu na cukroví" }?.date, today)
    }

    func testAnsweredOrTakenIsNotOfferedAgain() {
        let today = LocalDate(2026, 12, 1)
        XCTAssertNil(SeasonalChallenge.offer(on: today, answered: ["christmas-2026"], existingTitles: []))
        let christmas = SeasonalChallenge.all.first { $0.id == "christmas" }!
        let taken = Set(christmas.chores.map { $0.title.lowercased() })
        XCTAssertNil(SeasonalChallenge.offer(on: today, answered: [], existingTitles: taken))
    }

    func testNothingInQuietSeason() {
        XCTAssertNil(SeasonalChallenge.offer(on: LocalDate(2026, 8, 15), answered: [], existingTitles: []))
        XCTAssertEqual(SeasonalChallenge.offer(on: LocalDate(2026, 6, 20), answered: [], existingTitles: [])?.id, "summer")
        XCTAssertEqual(SeasonalChallenge.offer(on: LocalDate(2027, 3, 10), answered: [], existingTitles: [])?.id, "easter")
    }

    func testOnlyOneActiveChallenge() {
        let today = LocalDate(2026, 12, 1)
        let room = Room(name: "Jaro", symbolName: "leaf", colorHex: "#000000", sortIndex: -1,
                        challengeKey: "spring-2026", endsOn: LocalDate(2026, 12, 10))
        XCTAssertNil(SeasonalChallenge.offer(on: today, answered: [], existingTitles: [], rooms: [room]))
        let ended = Room(name: "Jaro", symbolName: "leaf", colorHex: "#000000", sortIndex: -1,
                         challengeKey: "spring-2026", endsOn: LocalDate(2026, 11, 30))
        XCTAssertEqual(SeasonalChallenge.offer(on: today, answered: [], existingTitles: [], rooms: [ended])?.id, "christmas")
    }
}
