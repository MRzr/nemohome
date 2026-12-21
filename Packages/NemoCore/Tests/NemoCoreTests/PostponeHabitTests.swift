import XCTest
@testable import NemoCore

final class PostponeHabitTests: XCTestCase {
    let today = LocalDate(2026, 12, 19)

    func testEveryTwoDaysShiftsWholeSeries() {
        var planner = Planner()
        let start = today.adding(days: -4)   // scheduled -4, -2, today, +2 …
        let habit = Habit(name: "Zálivka", emoji: "🪴", colorHex: "#4CAF50", recurrence: .everyDays(2, from: start))
        planner.addHabit(habit)
        planner.setHabit(habit.id, on: today.adding(days: -2), slot: 0, status: .done)

        XCTAssertTrue(planner.postponeHabitToTomorrow(habit.id, today: today))
        let moved = planner.habits[0]
        let checks = planner.completions(of: habit.id)

        // Today is skipped (doesn't break the streak), tomorrow and every 2nd day after is scheduled.
        XCTAssertEqual(HabitStats.status(of: moved, on: today, today: today, completions: checks), .skipped)
        XCTAssertTrue(RecurrenceEngine.isScheduled(today.adding(days: 1), rule: moved.recurrence))
        XCTAssertFalse(RecurrenceEngine.isScheduled(today.adding(days: 2), rule: moved.recurrence))
        XCTAssertTrue(RecurrenceEngine.isScheduled(today.adding(days: 3), rule: moved.recurrence))
        // History keeps the old schedule.
        XCTAssertEqual(HabitStats.status(of: moved, on: today.adding(days: -2), today: today, completions: checks), .done)
        XCTAssertEqual(HabitStats.status(of: moved, on: today.adding(days: -1), today: today, completions: checks), .notScheduled)
        XCTAssertEqual(moved.firstStartDate, start)
        // Tomorrow it's due and pending.
        let tomorrow = today.adding(days: 1)
        XCTAssertEqual(HabitStats.status(of: moved, on: tomorrow, today: tomorrow, completions: checks), .pending)
    }

    func testDailyHabitIsOnlySkipped() {
        var planner = Planner()
        let habit = Habit(name: "Voda", emoji: "💧", colorHex: "#60A5FA", recurrence: .everyDay(from: today.adding(days: -3)))
        planner.addHabit(habit)
        XCTAssertFalse(planner.postponeHabitToTomorrow(habit.id, today: today))
        XCTAssertEqual(planner.habits[0].recurrence, habit.recurrence)
        XCTAssertNil(planner.habits[0].earlierRules)
        XCTAssertEqual(HabitStats.status(of: planner.habits[0], on: today, today: today,
                                         completions: planner.completions(of: habit.id)), .skipped)
    }
}

final class RoomIconTests: XCTestCase {
    func testSuggestedSymbols() {
        XCTAssertEqual(RoomIcons.suggestedSymbol(for: "Kuchyně"), "fork.knife")
        XCTAssertEqual(RoomIcons.suggestedSymbol(for: "obývák"), "sofa")
        XCTAssertEqual(RoomIcons.suggestedSymbol(for: "Dětský pokoj"), "teddybear")
        XCTAssertEqual(RoomIcons.suggestedSymbol(for: "Koupelna nahoře"), "shower")
        XCTAssertEqual(RoomIcons.suggestedSymbol(for: "WC"), "toilet")
        XCTAssertEqual(RoomIcons.suggestedSymbol(for: "Garáž"), "car")
        XCTAssertNil(RoomIcons.suggestedSymbol(for: "Xyz"))
        // Every preset room keeps its own icon.
        for room in Room.presets() where room.name != "Technická místnost" {
            XCTAssertEqual(RoomIcons.suggestedSymbol(for: room.name), room.symbolName, room.name)
        }
    }
}

final class BackupTests: XCTestCase {
    func testRoundTripAndLegacyFile() throws {
        let today = LocalDate(2026, 12, 19)
        let sample = SampleData.make(today: today)
        let state = NemoState(planner: sample.planner, household: sample.household, members: sample.members,
                              rooms: sample.rooms, categories: sample.categories, notificationSettings: NotificationSettings())
        let me = sample.members.first?.id
        let data = try NemoBackup(state: state, meID: me, appVersion: "0.11.5").encoded()
        let back = try NemoBackup.decode(data)
        XCTAssertEqual(back.meID, me)
        XCTAssertEqual(back.appVersion, "0.11.5")
        XCTAssertEqual(back.state.planner.habits.map(\.id), state.planner.habits.map(\.id))
        XCTAssertEqual(back.state.planner.habitCompletions.count, state.planner.habitCompletions.count)
        XCTAssertEqual(back.state.rooms.map(\.id), state.rooms.map(\.id))
        // The old nemo-state.json (a bare state) is accepted too.
        let legacy = try NemoBackup.decode(JSONEncoder().encode(state))
        XCTAssertNil(legacy.meID)
        XCTAssertEqual(legacy.state.members.map(\.id), state.members.map(\.id))
        XCTAssertThrowsError(try NemoBackup.decode(Data("{}".utf8)))
        XCTAssertEqual(NemoBackup.fileName(on: today), "NEMO-home-zaloha-2026-12-19.json")
    }
}

final class FishNudgeTests: XCTestCase {
    func testFishTravelsAndNotifies() throws {
        let today = LocalDate(2026, 12, 19)
        let sample = SampleData.make(today: today)
        let barbora = HouseholdMember(displayName: "Barbora", avatarEmoji: "🐠", colorHex: "#F28C38", role: .owner)
        let matej = HouseholdMember(displayName: "Matěj", avatarEmoji: "🐳", colorHex: "#60A5FA")
        let old = NemoState(planner: sample.planner, household: sample.household, members: [barbora, matej],
                            rooms: [], categories: [], notificationSettings: NotificationSettings())
        var new = old
        new.nudges = [FishNudge(from: barbora.id, to: matej.id, mood: .happy)]

        // Stored as a shared household record and read back.
        let records = try RecordCodec.records(from: new)
        let fish = records.filter { $0.kind == .nudge }
        XCTAssertEqual(fish.count, 1)
        XCTAssertTrue(fish[0].isShared)
        XCTAssertEqual(RecordCodec.state(from: records)?.state.nudges.map(\.id), new.nudges.map(\.id))

        // Matěj gets a notification, Barbora (the sender) doesn't.
        let forMatej = HouseholdNews.items(old: old, new: new, me: matej.id, settings: NotificationSettings())
        XCTAssertEqual(forMatej.first?.body, "Barbora ti posílá usměvavou rybičku.")
        XCTAssertTrue(HouseholdNews.items(old: old, new: new, me: barbora.id, settings: NotificationSettings()).isEmpty)
        // Only once.
        XCTAssertTrue(HouseholdNews.items(old: new, new: new, me: matej.id, settings: NotificationSettings()).isEmpty)
    }

    func testOldFilesHaveNoFish() throws {
        let sample = SampleData.make(today: LocalDate(2026, 12, 19))
        let state = NemoState(planner: sample.planner, household: sample.household, members: sample.members,
                              rooms: sample.rooms, categories: sample.categories, notificationSettings: NotificationSettings())
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as! [String: Any]
        json.removeValue(forKey: "nudges")
        let decoded = try JSONDecoder().decode(NemoState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertTrue(decoded.nudges.isEmpty)
        XCTAssertFalse(FishNudge(from: UUID(), to: UUID(), mood: .grumpy, sentAt: Date(timeIntervalSinceNow: -15 * 86_400)).isFresh())
    }

    func testFishMoodsAndUnknownMoodFromNewerVersion() throws {
        XCTAssertEqual(FishNudge.Mood.allCases.count, 4)
        XCTAssertEqual(FishNudge.Mood.loving.czechAccusative, "zamilovanou rybičku")
        let data = Data(#"["cheering","dancing"]"#.utf8)
        XCTAssertEqual(try JSONDecoder().decode([FishNudge.Mood].self, from: data), [.cheering, .happy])
    }
}
