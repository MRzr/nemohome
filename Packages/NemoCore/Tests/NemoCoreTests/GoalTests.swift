import XCTest
@testable import NemoCore

final class GoalTests: XCTestCase {
    let jan1 = LocalDate(2027, 1, 1)

    func emptyState() -> NemoState {
        let sample = SampleData.make(today: jan1)
        return NemoState(planner: Planner(), household: sample.household, members: sample.members,
                         rooms: sample.rooms, categories: sample.categories, notificationSettings: NotificationSettings())
    }

    func books(_ value: Double? = nil, on day: LocalDate? = nil) -> Goal {
        var g = Goal(title: "Přečíst 12 knih", horizon: .year, startsOn: jan1, endsOn: LocalDate(2027, 12, 31),
                     cadence: .monthly, measure: .target, target: 12, unit: "knih")
        if let value, let day { g.checkIn(.init(date: day, mood: 4, value: value)) }
        return g
    }

    func testPeriods() {
        XCTAssertEqual(Goal.Horizon.quarter.period(containing: LocalDate(2027, 5, 14)),
                       LocalDate(2027, 4, 1)...LocalDate(2027, 6, 30))
        XCTAssertEqual(Goal.Horizon.month.nextPeriod(after: LocalDate(2027, 12, 3)),
                       LocalDate(2028, 1, 1)...LocalDate(2028, 1, 31))
        XCTAssertEqual(Goal.new(horizon: .month, today: LocalDate(2027, 2, 10)).endsOn, LocalDate(2027, 2, 28))
        XCTAssertEqual(books().periodLabel, "Rok 2027")
    }

    func testProgressAndPace() {
        let mid = LocalDate(2027, 7, 1)
        XCTAssertEqual(books().pace(on: mid), .notStarted)
        let behind = books(3, on: mid)
        XCTAssertEqual(behind.progress, 0.25, accuracy: 0.001)
        XCTAssertEqual(behind.pace(on: mid), .behind)
        XCTAssertEqual(books(6, on: mid).pace(on: mid), .onTrack)
        XCTAssertEqual(books(9, on: mid).pace(on: mid), .ahead)
        XCTAssertEqual(books(12, on: mid).pace(on: mid), .achieved)
        XCTAssertEqual(behind.progressText, "3 z 12 knih")
        // 9 books left in 26 weeks.
        XCTAssertEqual(behind.neededPerWeek(on: mid)!, 9 / (184.0 / 7), accuracy: 0.01)
    }

    func testMilestonesAndFeeling() {
        var steps = Goal(title: "Sklep", horizon: .quarter, startsOn: jan1, endsOn: LocalDate(2027, 3, 31),
                         measure: .milestones, milestones: [.init(title: "A", doneOn: jan1), .init(title: "B"), .init(title: "C"), .init(title: "D")])
        XCTAssertEqual(steps.progress, 0.25)
        steps.milestones[1].doneOn = jan1
        XCTAssertEqual(steps.progressText, "2 z 4 kroků")
        var rest = Goal(title: "Víc odpočívat", horizon: .month, startsOn: jan1, endsOn: LocalDate(2027, 1, 31), measure: .feeling)
        rest.checkIn(.init(date: LocalDate(2027, 1, 8), mood: 2))
        XCTAssertEqual(rest.pace(on: LocalDate(2027, 1, 8)), .behind)
        rest.checkIn(.init(date: LocalDate(2027, 1, 15), mood: 5))
        XCTAssertEqual(rest.progress, ((2.0 + 5) / 2 - 1) / 4, accuracy: 0.001)
        XCTAssertEqual(rest.pace(on: LocalDate(2027, 1, 15)), .ahead)
    }

    func testCheckInSchedule() {
        var weekly = Goal(title: "Běh", horizon: .month, startsOn: jan1, endsOn: LocalDate(2027, 1, 31), cadence: .weekly)
        XCTAssertFalse(weekly.isCheckInDue(on: LocalDate(2027, 1, 7)))
        XCTAssertTrue(weekly.isCheckInDue(on: LocalDate(2027, 1, 8)))
        weekly.checkIn(.init(date: LocalDate(2027, 1, 9), mood: 3))
        XCTAssertEqual(weekly.nextCheckIn, LocalDate(2027, 1, 16))
        XCTAssertFalse(weekly.isCheckInDue(on: LocalDate(2027, 1, 12)))
        // The last one is on the final day; afterwards the review waits.
        weekly.checkIn(.init(date: LocalDate(2027, 1, 28), mood: 3))
        XCTAssertEqual(weekly.nextCheckIn, LocalDate(2027, 1, 31))
        XCTAssertTrue(weekly.needsReview(on: LocalDate(2027, 2, 1)))
        weekly.outcome = .partly
        XCTAssertFalse(weekly.needsReview(on: LocalDate(2027, 2, 1)))
        XCTAssertFalse(weekly.isCheckInDue(on: LocalDate(2027, 2, 1)))
        XCTAssertEqual(books().nextCheckIn, LocalDate(2027, 2, 1))
    }

    func testStreakAndOneCheckInPerDay() {
        var g = Goal(title: "x", startsOn: jan1, endsOn: LocalDate(2027, 12, 31), cadence: .weekly)
        for d in [1, 8, 15, 15, 22] { g.checkIn(.init(date: LocalDate(2027, 1, d), mood: 3)) }
        XCTAssertEqual(g.checkIns.count, 4)
        XCTAssertEqual(g.checkInStreak, 4)
        g.checkIn(.init(date: LocalDate(2027, 2, 20), mood: 3))
        XCTAssertEqual(g.checkInStreak, 1)
    }

    func testContinuedAndSuggestedOutcome() {
        var savings = Goal(title: "Spořit", horizon: .month, startsOn: LocalDate(2027, 1, 5), endsOn: LocalDate(2027, 1, 31),
                           measure: .target, target: 5000, unit: "Kč", milestones: [.init(title: "a", doneOn: jan1)])
        savings.checkIn(.init(date: LocalDate(2027, 1, 31), mood: 4, value: 3000))
        XCTAssertEqual(savings.suggestedOutcome, .partly)
        let next = savings.continued(today: LocalDate(2027, 2, 1), keepValue: true)
        XCTAssertEqual(next.startsOn, LocalDate(2027, 2, 1))
        XCTAssertEqual(next.endsOn, LocalDate(2027, 2, 28))
        XCTAssertEqual(next.startValue, 3000)
        XCTAssertTrue(next.checkIns.isEmpty)
        XCTAssertFalse(next.milestones[0].isDone)
    }

    func testRecordsKeepGoalsAndSharing() throws {
        var state = emptyState()
        var shared = books()
        shared.shared = true
        state.goals = [books(), shared]
        let records = try RecordCodec.records(from: state)
        let goalRecords = records.filter { $0.kind == .goal }
        XCTAssertEqual(goalRecords.count, 2)
        XCTAssertEqual(goalRecords.filter(\.isShared).count, 1)
        XCTAssertEqual(RecordCodec.state(from: records)?.state.goals.count, 2)
    }

    func testNotificationOnCheckInDay() {
        let state = emptyState()
        var settings = state.notificationSettings
        settings.maxPerDay = 10
        let plan = NotificationPlanner.plan(planner: state.planner, settings: settings, today: LocalDate(2027, 1, 30),
                                            now: TimeOfDay(8, 0), memberID: nil,
                                            goals: [books()], days: 5)
        let goal = plan.filter { $0.thread == "goals" }
        XCTAssertEqual(goal.map(\.day), [LocalDate(2027, 2, 1)])
        XCTAssertTrue(goal[0].body.contains("Přečíst 12 knih"))
        XCTAssertNotNil(goal[0].goalID)
    }

    func testYearSummary() {
        let mid = LocalDate(2027, 7, 1)
        let s = Goals.summary([books(6, on: mid), books(12, on: mid), books(1, on: mid)], year: 2027, today: mid)
        XCTAssertEqual(s.total, 3)
        XCTAssertEqual(s.achieved, 1)
        XCTAssertEqual(s.onTrack, 1)
    }
}

final class UsedMembersTests: XCTestCase {
    func testUnusedNamesakesAreHidden() {
        let fox = HouseholdMember(displayName: "Barbora", avatarEmoji: "🦊", colorHex: "#888888")
        let fish = HouseholdMember(displayName: "Barbora", avatarEmoji: "🐠", colorHex: "#F28C38")
        let bear = HouseholdMember(displayName: "Matěj", avatarEmoji: "🐻", colorHex: "#888888")
        let whale = HouseholdMember(displayName: "Matěj", avatarEmoji: "🐳", colorHex: "#4C8BF5")
        let solo = HouseholdMember(displayName: "Babička", avatarEmoji: "👵", colorHex: "#888888")
        let sample = SampleData.make(today: LocalDate(2027, 1, 1))
        var state = NemoState(planner: Planner(), household: sample.household, members: [fish, whale, fox, bear, solo],
                              rooms: [], categories: [], notificationSettings: NotificationSettings())
        state.planner.tasks = [TaskItem(kind: .home, title: "Vysát", assigneeIDs: [bear.id])]
        state.goals = [Goal(title: "x", startsOn: LocalDate(2027, 1, 1), endsOn: LocalDate(2027, 2, 1), ownerID: fox.id)]
        XCTAssertEqual(state.usedMembers(deviceMemberID: nil).map(\.avatarEmoji), ["🦊", "🐻", "👵"])
        // Nobody used yet: the first of each name stays.
        state.planner.tasks = []
        state.goals = []
        XCTAssertEqual(state.usedMembers(deviceMemberID: nil).map(\.avatarEmoji), ["🐠", "🐳", "👵"])
        XCTAssertEqual(state.usedMembers(deviceMemberID: fox.id).map(\.avatarEmoji), ["🐳", "🦊", "👵"])
    }
}

final class GoalAquariumTests: XCTestCase {
    func testAchievedGoalsAndCheckInsHelpTheTank() {
        let today = LocalDate(2027, 1, 20)
        let planner = Planner()
        let base = Aquarium.build(planner: planner, memberID: nil, today: today)
        var month = Goal(title: "m", horizon: .month, startsOn: LocalDate(2026, 12, 1), endsOn: LocalDate(2026, 12, 31))
        month.outcome = .achieved
        var year = Goal(title: "y", horizon: .year, startsOn: LocalDate(2026, 1, 1), endsOn: LocalDate(2026, 12, 31))
        year.outcome = .achieved
        XCTAssertGreaterThan(Aquarium.goalBonus(year), Aquarium.goalBonus(month))
        let withGoals = Aquarium.build(planner: planner, memberID: nil, today: today, goals: [month, year])
        XCTAssertEqual(withGoals.plants.count, (5 + 30) / Aquarium.homePerPlant)
        XCTAssertTrue(withGoals.treasures.contains("🏆"))
        XCTAssertGreaterThan(withGoals.level, base.level)

        // A check-in counts as activity: the water stays clean.
        var running = Goal(title: "r", horizon: .year, startsOn: LocalDate(2027, 1, 1), endsOn: LocalDate(2027, 12, 31))
        running.checkIn(.init(date: today, mood: 4))
        let fresh = Aquarium.build(planner: planner, memberID: nil, today: today, goals: [running])
        XCTAssertEqual(fresh.daysIdle, 0)
        XCTAssertGreaterThan(fresh.liveliness, 0)
    }
}

final class GoalFeelingTests: XCTestCase {
    func testFeelingCountsAndOldDataDecodes() throws {
        var g = Goal(title: "Víc odpočívat", horizon: .month, startsOn: LocalDate(2027, 1, 1), endsOn: LocalDate(2027, 1, 31), measure: .feeling)
        g.checkIn(.init(date: LocalDate(2027, 1, 8), mood: 2, tags: ["⏰ Nemám čas", "😴 Chybí motivace"]))
        g.checkIn(.init(date: LocalDate(2027, 1, 15), mood: 3, tags: ["⏰ Nemám čas"]))
        XCTAssertEqual(g.feelingCounts.first?.tag, "⏰ Nemám čas")
        XCTAssertEqual(g.feelingCounts.first?.count, 2)
        // A check-in saved before 0.21 (no tags) still loads.
        let old = #"{"id":"6F1C2D0E-0000-4000-8000-000000000001","date":{"year":2027,"month":1,"day":8},"mood":4,"note":""}"#
        let decoded = try JSONDecoder().decode(Goal.CheckIn.self, from: Data(old.utf8))
        XCTAssertNil(decoded.tags)
    }

    func testIconSuggestedFromTheGoalsWords() {
        XCTAssertEqual(Goals.suggestedSymbol(for: "Uběhnout půlmaraton"), "figure.run")
        XCTAssertEqual(Goals.suggestedSymbol(for: "Přečíst 12 knih"), "book.fill")
        XCTAssertEqual(Goals.suggestedSymbol(for: "Ušetřit 50 000 Kč"), "banknote.fill")
        XCTAssertEqual(Goals.suggestedSymbol(for: "Naučit se španělsky"), "character.bubble.fill")
        XCTAssertEqual(Goals.suggestedSymbol(for: "Méně času na mobilu"), "iphone.slash")
        XCTAssertNil(Goals.suggestedSymbol(for: "Xyz"))
    }
}
