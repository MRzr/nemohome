import XCTest
@testable import NemoCore

/// 0.34: splitting the year, steps with dates, looking back.
final class GoalPlanTests: XCTestCase {
    let jan2 = LocalDate(2027, 1, 2)
    let dec31 = LocalDate(2027, 12, 31)

    func number(_ target: Double, unit: String = "knih", from start: Double = 0, startsOn: LocalDate? = nil,
                _ values: [(LocalDate, Double)] = []) -> Goal {
        var g = Goal(title: "Cíl", horizon: .year, startsOn: startsOn ?? jan2, endsOn: dec31, cadence: .monthly,
                     measure: .target, target: target, unit: unit, startValue: start)
        for (day, value) in values { g.checkIn(.init(date: day, mood: 4, value: value)) }
        return g
    }

    func planned(_ goal: Goal, _ day: LocalDate) -> [Double]? { goal.split(on: day)?.parts.map(\.planned) }

    func emptyState() -> NemoState {
        let sample = SampleData.make(today: jan2)
        return NemoState(planner: Planner(), household: sample.household, members: sample.members,
                         rooms: sample.rooms, categories: sample.categories, notificationSettings: NotificationSettings())
    }

    // MARK: Split

    func testEvenSplit() {
        XCTAssertEqual(planned(number(12), jan2), [3, 3, 3, 3])
        XCTAssertEqual(planned(number(50_000), jan2), [12_500, 12_500, 12_500, 12_500])
        XCTAssertEqual(planned(number(10), jan2)?.reduce(0, +), 10)
        // Started in the middle of May: a shorter first part gets less.
        let may = number(12, startsOn: LocalDate(2027, 5, 15)).split(on: LocalDate(2027, 5, 15))!
        XCTAssertEqual(may.parts.map(\.label), ["2. čtvrtletí", "3. čtvrtletí", "4. čtvrtletí"])
        XCTAssertEqual(may.parts.map(\.planned), [2, 5, 5])
        // A quarter into months; a month and a feeling aren't split.
        var quarter = Goal.new(horizon: .quarter, today: jan2)
        quarter.target = 6
        XCTAssertEqual(quarter.split(on: jan2)?.parts.map(\.label), ["leden", "únor", "březen"])
        XCTAssertEqual(planned(quarter, jan2), [2, 2, 2])
        quarter.horizon = .month
        XCTAssertNil(quarter.split(on: jan2))
    }

    func testDelayIsSpreadOverTheRest() {
        // One book instead of three in the first quarter: 11 left for three quarters.
        let goal = number(12, [(LocalDate(2027, 3, 31), 1), (LocalDate(2027, 5, 2), 2)])
        let split = goal.split(on: LocalDate(2027, 5, 2))!
        XCTAssertEqual(split.parts.map(\.planned), [3, 4, 3, 4])
        XCTAssertEqual(split.parts.map(\.original), [3, 3, 3, 3])
        XCTAssertEqual(split.parts.map(\.done), [1, 1, 0, 0])
        XCTAssertEqual(split.parts.map(\.state), [.past, .current, .future, .future])
        XCTAssertEqual(split.behind, 2)
        // Within the quarter the plan stays put.
        XCTAssertEqual(planned(goal, LocalDate(2027, 6, 30)), [3, 4, 3, 4])
        // Ahead: less is left.
        let fast = number(12, [(LocalDate(2027, 3, 31), 6)]).split(on: LocalDate(2027, 4, 1))!
        XCTAssertEqual(fast.parts.map(\.planned), [3, 2, 2, 2])
        XCTAssertEqual(fast.behind, -3)
        // All done.
        XCTAssertEqual(planned(number(12, [(LocalDate(2027, 3, 31), 12)]), LocalDate(2027, 4, 1)), [3, 0, 0, 0])
    }

    func testCheckInJustAfterTheQuarterCountsForIt() {
        let goal = number(12, [(LocalDate(2027, 3, 2), 2), (LocalDate(2027, 4, 2), 3)])
        let split = goal.split(on: LocalDate(2027, 4, 2))!
        XCTAssertEqual(split.parts[0].done, 3)
        XCTAssertEqual(split.current?.done, 0)
        XCTAssertEqual(split.behind, 0)
    }

    func testSplitDownwardsAndOutsideTheGoal() {
        let weight = number(72, unit: "kg", from: 80, [(LocalDate(2027, 2, 1), 79)])
        XCTAssertEqual(planned(weight, LocalDate(2027, 2, 1)), [2, 2, 2, 2])
        XCTAssertEqual(weight.split(on: LocalDate(2027, 2, 1))?.current?.done, 1)
        XCTAssertNil(number(12).split(on: LocalDate(2026, 12, 30))?.current)
        XCTAssertEqual(number(12).split(on: LocalDate(2028, 1, 3))?.parts.map(\.state), [.past, .past, .past, .past])
    }

    // MARK: Steps

    func steps() -> Goal {
        Goal(title: "Sklep", horizon: .year, startsOn: jan2, endsOn: dec31, measure: .milestones, milestones: [
            .init(title: "A", doneOn: jan2, dueOn: LocalDate(2027, 1, 5)),
            .init(title: "B", dueOn: LocalDate(2027, 2, 1)),
            .init(title: "C", dueOn: LocalDate(2027, 11, 1)),
            .init(title: "D", dueOn: LocalDate(2027, 12, 1)),
        ])
    }

    func testStepsForToday() {
        let goal = steps()
        XCTAssertEqual(Goals.stepsForToday([goal], today: jan2).map(\.step.title), ["B"])
        XCTAssertEqual(Goals.stepsForToday([goal], today: LocalDate(2027, 2, 3)).map(\.step.title), ["B", "C"])
        var finished = goal
        finished.outcome = .achieved
        XCTAssertTrue(Goals.stepsForToday([finished], today: jan2).isEmpty)
    }

    func testPaceFollowsTheDates() {
        var goal = steps()
        // Nothing is due between February and November, so waiting isn't being behind.
        goal.milestones[1].doneOn = LocalDate(2027, 2, 1)
        XCTAssertEqual(goal.pace(on: LocalDate(2027, 10, 1)), .onTrack)
        XCTAssertEqual(goal.pace(on: LocalDate(2027, 11, 2)), .behind)
    }

    // MARK: Storage

    func testOlderAppKeepsDatesOfASharedGoal() throws {
        var state = emptyState()
        var goal = steps()
        goal.shared = true
        goal.finishedOn = jan2
        state.goals = [goal]
        state.goalReflections = [GoalReflection(span: LookbackSpan(.month, containing: jan2), text: "Míň, ale častěji")]
        let records = try RecordCodec.records(from: state)
        XCTAssertEqual(RecordCodec.state(from: records)?.state.goals, [goal])
        XCTAssertEqual(RecordCodec.state(from: records)?.state.goalReflections, state.goalReflections)
        XCTAssertFalse(records.first { $0.kind == .goalReflection }!.isShared)

        // The goal's own record has the shape older versions know, so they have nothing to drop.
        let payload = String(decoding: records.first { $0.kind == .goal }!.payload, as: UTF8.self)
        XCTAssertFalse(payload.contains("dueOn") || payload.contains("finishedOn"))

        // Backups keep everything too.
        let copy = try JSONDecoder().decode(NemoState.self, from: JSONEncoder().encode(state))
        XCTAssertEqual(copy.goals, [goal])
        XCTAssertEqual(copy.goalReflections, state.goalReflections)
    }

    func testExtrasAreDeletedOnlyWithTheirGoal() throws {
        var state = emptyState()
        state.goals = [steps()]
        let full = try RecordCodec.records(from: state)
        state.goals = []
        let without = try RecordCodec.records(from: state)
        XCTAssertEqual(Set(RecordCodec.changes(from: full, to: without).deletions.map(\.kind)), [.goal, .goalExtras])
        // iCloud delivered the dates first: they wait for the goal.
        let early = full.filter { $0.kind != .goal }
        XCTAssertTrue(RecordCodec.changes(from: early, to: without).deletions.isEmpty)
    }

    // MARK: Looking back

    func testLookback() {
        let me = UUID(), other = UUID()
        var books = number(12)
        books.title = "Knihy"
        // The check-in on 2 February is about January.
        books.checkIn(.init(date: LocalDate(2027, 2, 2), mood: 4, value: 2, memberID: me, tags: ["⏰ Nemám čas", "📈 Vidím pokrok"]))
        var rest = Goal(title: "Odpočívat", horizon: .month, startsOn: jan2, endsOn: LocalDate(2027, 1, 31), measure: .feeling)
        rest.checkIn(.init(date: LocalDate(2027, 1, 9), mood: 2, memberID: me, tags: ["⏰ Nemám čas", "💬 Nemocné děti"]))
        rest.checkIn(.init(date: LocalDate(2027, 1, 16), mood: 2, memberID: other, tags: ["😩 Jsem unavená"]))
        rest.outcome = .missed
        let goals = [rest, books, steps()]
        let today = LocalDate(2027, 2, 2)
        let january = LookbackSpan(.month, containing: jan2)
        let back = GoalLookback.build(goals, span: january, today: today, memberIDs: [me])
        XCTAssertEqual(back.wins.map(\.goal.title), ["Knihy", "Sklep"])
        XCTAssertEqual(back.wins[0].lines, ["2 z 12 knih (+2 za leden)"])
        XCTAssertEqual(back.wins[1].lines, ["Hotové kroky: A"])
        XCTAssertEqual(back.others.map(\.goal.title), ["Odpočívat"])
        XCTAssertEqual(back.obstacles, [.init(tag: "⏰ Nemám čas", count: 2)])
        XCTAssertEqual(back.custom.map(\.tag), ["💬 Nemocné děti"])
        XCTAssertNotNil(back.tip)
        XCTAssertEqual(january.heading, "Ohlédnutí za lednem")

        func waiting(_ day: LocalDate, _ written: [GoalReflection] = [], closed: Set<String> = []) -> LookbackSpan? {
            GoalLookback.waiting(goals, reflections: written, closed: closed, today: day, memberIDs: [me])?.span
        }
        XCTAssertEqual(waiting(today), january)
        XCTAssertNil(waiting(LocalDate(2027, 2, 11)))
        XCTAssertNil(waiting(today, closed: [january.key]))
        let note = GoalReflection(span: january, text: "Pevný den na čtení")
        XCTAssertNil(waiting(today, [note]))
        XCTAssertEqual(GoalLookback.carried([note], today: today), [note])
        XCTAssertTrue(GoalLookback.carried([note], today: LocalDate(2027, 3, 1)).isEmpty)
        // In January the whole year comes first.
        XCTAssertEqual(waiting(LocalDate(2028, 1, 5))?.key, "year-2027-01-01")
        // Nothing to look back at, nothing offered.
        XCTAssertNil(GoalLookback.waiting([books], reflections: [], closed: [], today: LocalDate(2027, 1, 5), memberIDs: [me]))
    }

    func testEveryObstacleHasATip() {
        for tag in Goal.feelingGroups[1].options { XCTAssertNotNil(GoalLookback.tips[tag], tag) }
    }
}
