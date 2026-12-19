import XCTest
@testable import NemoCore

final class Phase5Tests: XCTestCase {
    let today = LocalDate(2026, 12, 19)
    let me = UUID()
    let partner = UUID()

    private var members: [HouseholdMember] {
        [HouseholdMember(id: me, displayName: "Barbora", avatarEmoji: "🐠", colorHex: "#F28C38", role: .owner),
         HouseholdMember(id: partner, displayName: "Matěj", avatarEmoji: "🐳", colorHex: "#60A5FA")]
    }

    private func state(_ planner: Planner) -> NemoState {
        NemoState(planner: planner, household: Household(name: "Doma", ownerMemberID: me), members: members, rooms: [],
                  categories: [], notificationSettings: NotificationSettings())
    }

    // MARK: Notifications

    func testMorningSummaryAndEveningHabits() {
        var planner = Planner()
        var reading = Habit(name: "Čtení", emoji: "📚", colorHex: "#9B7BE0", recurrence: .everyDay(from: today.adding(days: -10)))
        reading.timing = .evening
        planner.addHabit(reading)
        planner.addTask(TaskItem(kind: .home, title: "Vynést koš", recurrence: ChoreInterval(1, .days).rule(from: today),
                                 isShared: true), date: today, actor: me, today: today)
        let plan = NotificationPlanner.plan(planner: planner, settings: NotificationSettings(), today: today,
                                            now: TimeOfDay(6, 0), memberID: me, days: 2)
        XCTAssertTrue(plan.contains { $0.id == "nemo-plan-morning-\(today)" && $0.time == TimeOfDay(7, 0) })
        let evening = plan.first { $0.id == "nemo-plan-evening-\(today)" }
        XCTAssertEqual(evening?.body, "Ještě tě čeká: Čtení.")
        // Later in the day the morning summary is in the past.
        let later = NotificationPlanner.plan(planner: planner, settings: NotificationSettings(), today: today,
                                             now: TimeOfDay(12, 0), memberID: me, days: 1)
        XCTAssertFalse(later.contains { $0.id.hasPrefix("nemo-plan-morning") })
        XCTAssertTrue(later.contains { $0.id.hasPrefix("nemo-plan-evening") })
    }

    func testQuietHoursAndLimit() {
        var settings = NotificationSettings()
        settings.quietHoursStart = TimeOfDay(19, 0)
        settings.quietHoursEnd = TimeOfDay(7, 0)
        XCTAssertTrue(NotificationPlanner.isQuiet(TimeOfDay(20, 0), settings: settings))
        XCTAssertTrue(NotificationPlanner.isQuiet(TimeOfDay(3, 0), settings: settings))
        XCTAssertFalse(NotificationPlanner.isQuiet(TimeOfDay(7, 0), settings: settings))
        XCTAssertFalse(NotificationPlanner.isQuiet(TimeOfDay(12, 0), settings: settings))
    }

    func testHouseholdNews() {
        var planner = Planner()
        planner.addTask(TaskItem(kind: .home, title: "Vynést koš", recurrence: ChoreInterval(2, .days).rule(from: today),
                                 isShared: true), date: today, actor: me, today: today)
        let old = state(planner)
        var newPlanner = planner
        let occ = newPlanner.openOccurrences(on: today)[0]
        _ = try? newPlanner.complete(occ.id, on: today, by: partner)
        newPlanner.addTask(TaskItem(kind: .home, title: "Vysát", assigneeIDs: [me], isShared: true, createdBy: partner),
                           date: today, actor: partner, today: today)
        var settings = NotificationSettings()
        settings.sharedChanges = true
        let news = HouseholdNews.items(old: old, new: state(newPlanner), me: me, settings: settings)
        XCTAssertEqual(news.map(\.title), ["✅ Vynést koš", "📌 Nový úkol pro tebe"])
        XCTAssertEqual(news.last?.body, "Vysát (přidal(a) Matěj)")
        // My own completion is no news for me.
        XCTAssertTrue(HouseholdNews.items(old: old, new: state(newPlanner), me: partner, settings: settings)
            .allSatisfy { !$0.title.hasPrefix("✅") })
    }

    // MARK: Fair share

    func testFairShareSuggestsWhoDidLess() throws {
        var planner = Planner()
        for i in 0..<4 {
            planner.addTask(TaskItem(kind: .home, title: "Úkol \(i)", isShared: true), date: today, actor: me, today: today)
        }
        for (i, occ) in planner.openOccurrences(on: today).enumerated() {
            _ = try planner.complete(occ.id, on: today, by: i < 3 ? me : partner)
        }
        let pick = try XCTUnwrap(FairShare.suggestion(planner: planner, members: members, today: today))
        XCTAssertEqual(pick.memberID, partner)
        XCTAssertEqual(pick.done, 1)
        XCTAssertNil(FairShare.suggestion(planner: planner, members: [members[0]], today: today))
    }

    // MARK: Rewards

    func testShellsAndBadges() throws {
        var planner = Planner()
        planner.addTask(TaskItem(kind: .home, title: "Vytřít", isShared: true), date: today, actor: me, today: today)
        planner.addTask(TaskItem(kind: .home, title: "Vysát", isShared: true), date: today, actor: me, today: today)
        let occs = planner.openOccurrences(on: today)
        _ = try planner.complete(occs[0].id, on: today, by: me)
        _ = try planner.complete(occs[1].id, on: today, by: partner)
        XCTAssertEqual(Rewards.shells(planner: planner, memberID: me), 1)
        let badges = Rewards.badges(planner: planner, memberID: me, today: today)
        XCTAssertTrue(try XCTUnwrap(badges.first { $0.id == "first" }).isEarned)
        XCTAssertEqual(try XCTUnwrap(badges.first { $0.id == "shells50" }).progress, 1.0 / 50, accuracy: 0.0001)
    }

    // MARK: Seasonal

    func testSeasonalChoreComesBackEveryYear() {
        let windows = SeasonalChore("window.vertical.closed", "Umýt okna", month: 4, day: 10)
        XCTAssertEqual(windows.nextDate(after: today), LocalDate(2027, 4, 10))
        XCTAssertEqual(windows.nextDate(after: LocalDate(2027, 4, 10)), LocalDate(2027, 4, 10))
        let christmas = SeasonalChore("gift", "Předvánoční úklid", month: 12, day: 20)
        XCTAssertEqual(christmas.nextDate(after: today), LocalDate(2026, 12, 20))
        let next = RecurrenceEngine.dates(of: windows.rule(today: today), from: today, through: LocalDate(2028, 12, 31))
        XCTAssertEqual(next, [LocalDate(2027, 4, 10), LocalDate(2028, 4, 10)])
        XCTAssertEqual(windows.czechMonth, "v dubnu")
    }
}

final class WeeklyAndPhotoTests: XCTestCase {
    let sunday = LocalDate(2026, 12, 20)
    let me = UUID()
    let partner = UUID()

    func testWeeklyReport() throws {
        let members = [HouseholdMember(id: me, displayName: "Barbora", avatarEmoji: "🐠", colorHex: "#F28C38"),
                       HouseholdMember(id: partner, displayName: "Matěj", avatarEmoji: "🐳", colorHex: "#60A5FA")]
        var planner = Planner()
        let monday = sunday.adding(days: -6)
        for i in 0..<4 {
            planner.addTask(TaskItem(kind: .home, title: "Úkol \(i)", isShared: true), date: monday, actor: me, today: monday)
        }
        let occs = planner.openOccurrences(on: monday)
        for occ in occs.prefix(3) { _ = try planner.complete(occ.id, on: monday, by: me) }
        try planner.postpone(occs[3].id, to: monday.adding(days: 1), by: me)
        try planner.postpone(occs[3].id, to: monday.adding(days: 2), by: me)

        let report = WeeklyReport.build(planner: planner, members: members, end: sunday)
        XCTAssertEqual(report.start, monday)
        XCTAssertEqual(report.tasksDone, 3)
        XCTAssertEqual(report.lagging.first?.title, planner.task(occs[3].taskID)?.title)
        XCTAssertTrue(report.tip.contains("posunul"))
        XCTAssertEqual(report.householdSplit.first?.name, "Barbora")
        XCTAssertTrue(report.facts.first?.hasPrefix("Splněno 3 úkoly") == true)

        XCTAssertTrue(WeeklyReport.isReportDay(sunday))
        XCTAssertTrue(WeeklyReport.isReportDay(sunday.adding(days: 1)))
        XCTAssertFalse(WeeklyReport.isReportDay(sunday.adding(days: -1)))
        XCTAssertEqual(WeeklyReport.weekEnd(for: sunday.adding(days: 1)), sunday)
    }

    func testWeeklyNotificationOnSunday() {
        let plan = NotificationPlanner.plan(planner: Planner(), settings: NotificationSettings(), today: sunday.adding(days: -1),
                                            now: TimeOfDay(8, 0), memberID: nil, days: 3)
        XCTAssertEqual(plan.filter { $0.id.hasPrefix("nemo-plan-weekly") }.map(\.day), [sunday])
    }

    func testPhotoLabelsToChores() {
        let chores = PhotoChoreHints.suggestions(for: ["kitchen", "oven", "window", "houseplant", "oven"],
                                                 existing: ["Umýt okna"])
        let titles = chores.map(\.title)
        XCTAssertEqual(titles.first, "Vyčistit troubu")
        XCTAssertTrue(titles.contains("Zalít kytky"))
        XCTAssertFalse(titles.contains("Umýt okna"))
        XCTAssertEqual(titles.count, Set(titles).count)
        XCTAssertTrue(PhotoChoreHints.suggestions(for: ["sky", "cloud"]).isEmpty)
    }
}
