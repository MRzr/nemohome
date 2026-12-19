import XCTest
@testable import NemoCore

final class OccasionTests: XCTestCase {
    private let today = LocalDate(2026, 12, 19)

    func testNextDateAndYears() {
        let matej = Occasion(name: "Matěj", kind: .birthday, month: 3, day: 12, year: 1990)
        XCTAssertEqual(matej.next(after: today), LocalDate(2027, 3, 12))
        XCTAssertEqual(matej.sentence(when: "Dnes", on: LocalDate(2027, 3, 12)), "Dnes má Matěj narozeniny (37.)")
        let leap = Occasion(name: "Dědeček", kind: .birthday, month: 2, day: 29)
        XCTAssertEqual(leap.next(after: today), LocalDate(2027, 2, 28))
        let wedding = Occasion(name: "Svatba", kind: .anniversary, month: 12, day: 26, year: 2016)
        XCTAssertEqual(wedding.sentence(when: "Za týden", on: LocalDate(2026, 12, 26)), "Za týden je výročí: Svatba (10 let)")
    }

    func testUpcomingWithinAWeek() {
        let list = [Occasion(name: "Svatba", kind: .anniversary, month: 12, day: 26),
                    Occasion(name: "Ema", kind: .nameday, month: 12, day: 19),
                    Occasion(name: "Matěj", kind: .birthday, month: 3, day: 12)]
        let soon = Occasions.upcoming(list, today: today)
        XCTAssertEqual(soon.map(\.occasion.name), ["Ema", "Svatba"])
        XCTAssertEqual(soon.map(\.daysLeft), [0, 7])
        XCTAssertEqual(Occasion.when(daysLeft: 3), "Za 3 dny")
    }

    func testNotificationsWeekAheadAndOnTheDay() {
        let wedding = Occasion(name: "Svatba", kind: .anniversary, month: 12, day: 26, giftIdea: "Kytka")
        let plan = NotificationPlanner.plan(planner: Planner(), settings: NotificationSettings(), today: today,
                                            now: TimeOfDay(6, 0), memberID: nil, occasions: [wedding], days: 8)
        let notes = plan.filter { $0.thread == "occasions" }
        XCTAssertEqual(notes.map(\.day), [today, LocalDate(2026, 12, 26)])
        XCTAssertEqual(notes.first?.body, "Za týden je výročí: Svatba. Nápad na dárek: Kytka.")
        XCTAssertEqual(notes.last?.body, "Dnes je výročí: Svatba.")
    }

    func testStoredAsSharedRecords() throws {
        let me = UUID()
        var state = NemoState(planner: Planner(), household: Household(name: "Doma", ownerMemberID: me),
                              members: [HouseholdMember(id: me, displayName: "Bára", avatarEmoji: "🐠", colorHex: "#000000")],
                              rooms: [], categories: [], notificationSettings: NotificationSettings())
        state.occasions = [Occasion(name: "Ema", kind: .nameday, month: 12, day: 19)]
        let records = try RecordCodec.records(from: state)
        XCTAssertEqual(records.filter { $0.kind == .occasion }.map(\.isShared), [true])
        XCTAssertEqual(RecordCodec.state(from: records)?.state.occasions.first?.name, "Ema")
    }
}
