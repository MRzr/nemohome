import XCTest
@testable import NemoCore

final class TogetherDateTests: XCTestCase {
    private let start = TogetherDate(kind: .relationship, date: LocalDate(2018, 2, 25))

    func testDays() {
        XCTAssertEqual(start.days(on: LocalDate(2018, 2, 25)), 0)
        XCTAssertEqual(start.days(on: LocalDate(2018, 2, 26)), 1)
        XCTAssertEqual(start.days(on: LocalDate(2019, 2, 25)), 365)
        XCTAssertEqual(start.days(on: LocalDate(2018, 1, 1)), 0)
        XCTAssertEqual(start.dayWord(on: LocalDate(2018, 2, 26)), "den")
    }

    func testElapsedText() {
        XCTAssertEqual(start.elapsedText(on: LocalDate(2026, 12, 28)), "8 let, 10 měsíců a 3 dny")
        XCTAssertEqual(start.elapsedText(on: LocalDate(2019, 2, 25)), "1 rok")
        XCTAssertEqual(start.elapsedText(on: LocalDate(2019, 2, 24)), "11 měsíců a 30 dní")
        XCTAssertEqual(start.elapsedText(on: start.date), "Dnes to začalo")
    }

    func testEndOfMonthAndLeapDay() {
        let jan31 = TogetherDate(kind: .wedding, date: LocalDate(2025, 1, 31))
        XCTAssertEqual(jan31.elapsedText(on: LocalDate(2025, 2, 28)), "1 měsíc")
        XCTAssertEqual(jan31.elapsedText(on: LocalDate(2025, 3, 30)), "1 měsíc a 30 dní")
        let leap = TogetherDate(kind: .wedding, date: LocalDate(2024, 2, 29))
        XCTAssertEqual(leap.nextAnniversary(after: LocalDate(2024, 3, 1)).date, LocalDate(2025, 2, 28))
        XCTAssertEqual(leap.nextAnniversary(after: LocalDate(2027, 6, 1)).date, LocalDate(2028, 2, 29))
    }

    func testNextMilestones() {
        let onDay = start.nextAnniversary(after: LocalDate(2026, 2, 25))
        XCTAssertEqual(onDay.years, 9)
        XCTAssertEqual(onDay.date, LocalDate(2027, 2, 25))
        for (now, next) in [(0, 100), (100, 500), (500, 1000), (999, 1000), (1000, 2000)] {
            let round = start.nextRoundDays(after: start.date.adding(days: now))
            XCTAssertEqual(round.days, next)
            XCTAssertEqual(start.date.days(until: round.date), next)
        }
    }

    func testStoredSharedAndInBackups() throws {
        let sample = SampleData.make(today: LocalDate(2026, 12, 28))
        var state = NemoState(planner: sample.planner, household: sample.household, members: sample.members,
                              rooms: sample.rooms, categories: sample.categories,
                              notificationSettings: NotificationSettings())
        let wedding = TogetherDate(kind: .wedding, date: LocalDate(2022, 6, 4))
        state.togetherDates = [start, wedding]
        let records = try RecordCodec.records(from: state)
        XCTAssertTrue(records.filter { $0.kind == .togetherDate }.allSatisfy(\.isShared))
        XCTAssertEqual(RecordCodec.state(from: records.reversed())?.state.togetherDates, [start, wedding])

        let json = try JSONEncoder().encode(state)
        XCTAssertEqual(try JSONDecoder().decode(NemoState.self, from: json).togetherDates, [start, wedding])
        // A backup from before 0.27 has no such key.
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: json) as? [String: Any])
        old["togetherDates"] = nil
        let decoded = try JSONDecoder().decode(NemoState.self, from: JSONSerialization.data(withJSONObject: old))
        XCTAssertEqual(decoded.togetherDates, [])
    }
}
