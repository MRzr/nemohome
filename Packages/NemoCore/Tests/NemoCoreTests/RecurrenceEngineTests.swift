import XCTest
@testable import NemoCore

final class RecurrenceEngineTests: XCTestCase {

    func testLocalDateArithmeticAcrossMonthAndYear() {
        XCTAssertEqual(LocalDate(2026, 12, 31).adding(days: 1), LocalDate(2027, 1, 1))
        XCTAssertEqual(LocalDate(2028, 2, 28).adding(days: 1), LocalDate(2028, 2, 29))
        XCTAssertEqual(LocalDate(2027, 2, 28).adding(days: 1), LocalDate(2027, 3, 1))
        XCTAssertEqual(LocalDate(2026, 1, 31).adding(months: 1), LocalDate(2026, 2, 28))
        XCTAssertEqual(LocalDate(2026, 11, 30).adding(months: 3), LocalDate(2027, 2, 28))
        XCTAssertEqual(LocalDate(2026, 12, 19).weekday, .saturday)
        XCTAssertEqual(LocalDate(2026, 12, 19).startOfWeek, LocalDate(2026, 12, 14))
    }

    func testLocalDateIgnoresDaylightSavingSwitch() {
        // Europe/Prague switched to summer time on 2026-03-29.
        let prague = TimeZone(identifier: "Europe/Prague")!
        let beforeMidnight = LocalDate(2026, 3, 29).at(hour: 23, minute: 30, timeZone: prague)
        XCTAssertEqual(LocalDate(date: beforeMidnight, timeZone: prague), LocalDate(2026, 3, 29))
        XCTAssertEqual(LocalDate(2026, 3, 28).days(until: LocalDate(2026, 3, 30)), 2)
    }

    func testDaily() {
        let rule = RecurrenceRule.everyDays(3, from: LocalDate(2026, 12, 30))
        XCTAssertEqual(RecurrenceEngine.dates(of: rule, from: LocalDate(2026, 12, 30), through: LocalDate(2027, 1, 8)),
                       [LocalDate(2026, 12, 30), LocalDate(2027, 1, 2), LocalDate(2027, 1, 5), LocalDate(2027, 1, 8)])
    }

    func testWeeklyMultipleDays() {
        let rule = RecurrenceRule.weekly(on: [.tuesday, .friday], from: LocalDate(2026, 12, 19))
        XCTAssertEqual(RecurrenceEngine.dates(of: rule, from: LocalDate(2026, 12, 19), through: LocalDate(2027, 1, 2)),
                       [LocalDate(2026, 12, 22), LocalDate(2026, 12, 25), LocalDate(2026, 12, 29), LocalDate(2027, 1, 1)])
    }

    func testEveryTwoWeeks() {
        let rule = RecurrenceRule.weekly(on: [.monday], every: 2, from: LocalDate(2026, 12, 14))
        XCTAssertEqual(RecurrenceEngine.dates(of: rule, from: LocalDate(2026, 12, 1), through: LocalDate(2027, 1, 31)),
                       [LocalDate(2026, 12, 14), LocalDate(2026, 12, 28), LocalDate(2027, 1, 11), LocalDate(2027, 1, 25)])
    }

    func testMonthlyOn31stClampsToLastDayWithoutDrifting() {
        let rule = RecurrenceRule.monthly(day: .day(31), from: LocalDate(2027, 1, 31))
        XCTAssertEqual(RecurrenceEngine.dates(of: rule, from: LocalDate(2027, 1, 1), through: LocalDate(2027, 5, 31)),
                       [LocalDate(2027, 1, 31), LocalDate(2027, 2, 28), LocalDate(2027, 3, 31),
                        LocalDate(2027, 4, 30), LocalDate(2027, 5, 31)])
    }

    func testEveryThreeMonthsAcrossYearEnd() {
        let rule = RecurrenceRule.monthly(every: 3, day: .day(5), from: LocalDate(2026, 11, 5))
        XCTAssertEqual(RecurrenceEngine.dates(of: rule, from: LocalDate(2026, 11, 1), through: LocalDate(2027, 12, 31)),
                       [LocalDate(2026, 11, 5), LocalDate(2027, 2, 5), LocalDate(2027, 5, 5),
                        LocalDate(2027, 8, 5), LocalDate(2027, 11, 5)])
    }

    func testFirstAndLastWeekdayOfMonth() {
        let first = RecurrenceRule.monthly(day: .weekday(ordinal: 1, .saturday), from: LocalDate(2026, 12, 1))
        XCTAssertEqual(RecurrenceEngine.dates(of: first, from: LocalDate(2026, 12, 1), through: LocalDate(2027, 2, 28)),
                       [LocalDate(2026, 12, 5), LocalDate(2027, 1, 2), LocalDate(2027, 2, 6)])
        let last = RecurrenceRule.monthly(day: .weekday(ordinal: -1, .friday), from: LocalDate(2026, 12, 1))
        XCTAssertEqual(RecurrenceEngine.firstDate(onOrAfter: LocalDate(2026, 12, 1), rule: last), LocalDate(2026, 12, 25))
    }

    func testYearlyLeapDay() {
        let rule = RecurrenceRule.yearly(from: LocalDate(2028, 2, 29))
        XCTAssertEqual(RecurrenceEngine.dates(of: rule, from: LocalDate(2028, 1, 1), through: LocalDate(2032, 12, 31)),
                       [LocalDate(2028, 2, 29), LocalDate(2029, 2, 28), LocalDate(2030, 2, 28),
                        LocalDate(2031, 2, 28), LocalDate(2032, 2, 29)])
    }

    func testPreferredWeekdayMovesForward() {
        // Monthly on the 1st, preferably Saturday. 1 Jan 2027 is a Friday → Saturday 2 Jan.
        let rule = RecurrenceRule.monthly(day: .day(1), from: LocalDate(2027, 1, 1), preferred: .saturday)
        XCTAssertEqual(RecurrenceEngine.dates(of: rule, from: LocalDate(2027, 1, 1), through: LocalDate(2027, 3, 31)),
                       [LocalDate(2027, 1, 2), LocalDate(2027, 2, 6), LocalDate(2027, 3, 6)])
    }

    func testEndDateStopsTheRule() {
        var rule = RecurrenceRule.weekly(on: [.monday], from: LocalDate(2026, 12, 14))
        rule.endDate = LocalDate(2026, 12, 28)
        XCTAssertEqual(RecurrenceEngine.dates(of: rule, from: LocalDate(2026, 12, 1), through: LocalDate(2027, 3, 1)).count, 3)
        XCTAssertNil(RecurrenceEngine.nextDate(rule: rule, scheduledDate: LocalDate(2026, 12, 28),
                                               closedOn: LocalDate(2026, 12, 28), action: .completed))
    }

    // MARK: Next occurrence

    func testPostponedThenCompletedKeepsWeeklyTimetable() {
        // The spec example: Thursday bathroom, postponed to Saturday, done Saturday → next Thursday.
        let rule = RecurrenceRule.weekly(on: [.thursday], from: LocalDate(2026, 11, 1))
        let next = RecurrenceEngine.nextDate(rule: rule, scheduledDate: LocalDate(2026, 12, 3),
                                             closedOn: LocalDate(2026, 12, 5), action: .completed)
        XCTAssertEqual(next, LocalDate(2026, 12, 10))
    }

    func testCompletionAnchorCountsFromDoneDay() {
        let rule = RecurrenceRule.everyDays(4, from: LocalDate(2026, 11, 1), anchor: .completion)
        XCTAssertEqual(RecurrenceEngine.nextDate(rule: rule, scheduledDate: LocalDate(2026, 12, 3),
                                                 closedOn: LocalDate(2026, 12, 5), action: .completed),
                       LocalDate(2026, 12, 9))
    }

    func testSkipFollowsOriginalTimetableEvenWithCompletionAnchor() {
        let rule = RecurrenceRule.everyDays(4, from: LocalDate(2026, 11, 1), anchor: .completion)
        XCTAssertEqual(RecurrenceEngine.nextDate(rule: rule, scheduledDate: LocalDate(2026, 12, 3),
                                                 closedOn: LocalDate(2026, 12, 4), action: .skipped),
                       LocalDate(2026, 12, 7))
    }

    func testEarlyCompletionDoesNotPullNextSlotForward() {
        let rule = RecurrenceRule.weekly(on: [.thursday], from: LocalDate(2026, 11, 1))
        XCTAssertEqual(RecurrenceEngine.nextDate(rule: rule, scheduledDate: LocalDate(2026, 12, 10),
                                                 closedOn: LocalDate(2026, 12, 8), action: .completed),
                       LocalDate(2026, 12, 17))
    }

    func testLateCompletionJumpsToNextFutureSlot() {
        let rule = RecurrenceRule.weekly(on: [.thursday], from: LocalDate(2026, 11, 1))
        XCTAssertEqual(RecurrenceEngine.nextDate(rule: rule, scheduledDate: LocalDate(2026, 11, 26),
                                                 closedOn: LocalDate(2026, 12, 15), action: .completed),
                       LocalDate(2026, 12, 17))
    }

    func testMonthlyCompletionAnchorAtMonthEnd() {
        let rule = RecurrenceRule.monthly(every: 2, day: .day(31), from: LocalDate(2026, 1, 1), anchor: .completion)
        XCTAssertEqual(RecurrenceEngine.nextDate(rule: rule, scheduledDate: LocalDate(2026, 12, 31),
                                                 closedOn: LocalDate(2026, 12, 31), action: .completed),
                       LocalDate(2027, 2, 28))
    }

    func testQuotaOffersTomorrowUntilMetThenNextWeek() {
        let rule = RecurrenceRule(frequency: .timesPerWeek(2), startDate: LocalDate(2026, 12, 1))
        XCTAssertEqual(RecurrenceEngine.nextDate(rule: rule, scheduledDate: LocalDate(2026, 12, 15),
                                                 closedOn: LocalDate(2026, 12, 15), action: .completed, doneInPeriod: 1),
                       LocalDate(2026, 12, 16))
        XCTAssertEqual(RecurrenceEngine.nextDate(rule: rule, scheduledDate: LocalDate(2026, 12, 16),
                                                 closedOn: LocalDate(2026, 12, 16), action: .completed, doneInPeriod: 2),
                       LocalDate(2026, 12, 21))
    }

    func testStableIDsAreDeterministic() {
        let id = UUID()
        XCTAssertEqual(StableID.occurrence(taskID: id, scheduledDate: LocalDate(2026, 12, 19)),
                       StableID.occurrence(taskID: id, scheduledDate: LocalDate(2026, 12, 19)))
        XCTAssertNotEqual(StableID.occurrence(taskID: id, scheduledDate: LocalDate(2026, 12, 19)),
                          StableID.occurrence(taskID: id, scheduledDate: LocalDate(2026, 12, 20)))
    }

    func testCzechDescriptions() {
        XCTAssertEqual(RecurrenceRule.monthly(every: 3, day: .day(5), from: LocalDate(2026, 1, 5)).czechDescription,
                       "Každé 3 měsíce (5.)")
        XCTAssertEqual(RecurrenceRule.everyDays(4, from: LocalDate(2026, 1, 5), anchor: .completion).czechDescription,
                       "Každé 4 dny, počítá se od splnění")
    }
}
