import XCTest
@testable import NemoCore

final class DailyBackupsTests: XCTestCase {
    private var dir: URL!

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("daily-\(UUID().uuidString)")
    }

    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    private func state() -> NemoState {
        let sample = SampleData.make(today: LocalDate(2026, 12, 21))
        return NemoState(planner: sample.planner, household: sample.household, members: sample.members,
                         rooms: sample.rooms, categories: sample.categories, notificationSettings: NotificationSettings())
    }

    func testOncePerDayAndRoundTrip() throws {
        let backups = DailyBackups(directory: dir)
        let day = LocalDate(2026, 12, 21)
        let s = state()
        XCTAssertTrue(try backups.saveIfNeeded(NemoBackup(state: s, meID: nil, appVersion: "0.26.6"), today: day))
        XCTAssertFalse(try backups.saveIfNeeded(NemoBackup(state: s, meID: nil, appVersion: "0.26.6"), today: day))
        XCTAssertEqual(backups.days(), [day])
        let back = try backups.load(day)
        XCTAssertEqual(back.state.planner.tasks.count, s.planner.tasks.count)
        XCTAssertEqual(back.state.members.count, s.members.count)
    }

    func testEmptyHouseholdIsNotSaved() throws {
        var s = state()
        s.members = []
        XCTAssertFalse(try DailyBackups(directory: dir).saveIfNeeded(NemoBackup(state: s, meID: nil, appVersion: nil),
                                                                     today: LocalDate(2026, 12, 21)))
        XCTAssertTrue(DailyBackups(directory: dir).days().isEmpty)
    }

    func testKeepsTwoWeeksNewestFirst() throws {
        let backups = DailyBackups(directory: dir)
        let start = LocalDate(2026, 12, 1)
        for offset in 0..<20 {
            try backups.saveIfNeeded(NemoBackup(state: state(), meID: nil, appVersion: nil), today: start.adding(days: offset))
        }
        let days = backups.days()
        XCTAssertEqual(days.count, DailyBackups.keepDays)
        XCTAssertEqual(days.first, LocalDate(2026, 12, 20))
        XCTAssertEqual(days.last, LocalDate(2026, 12, 7))
    }

    func testFileNames() {
        XCTAssertEqual(DailyBackups.fileName(for: LocalDate(2026, 1, 5)), "nemo-day-2026-01-05.json")
        XCTAssertEqual(DailyBackups.day(fromFileName: "nemo-day-2026-01-05.json"), LocalDate(2026, 1, 5))
        XCTAssertNil(DailyBackups.day(fromFileName: "nemo-day-2026-02-31.json"))
        XCTAssertNil(DailyBackups.day(fromFileName: "other.json"))
    }
}
