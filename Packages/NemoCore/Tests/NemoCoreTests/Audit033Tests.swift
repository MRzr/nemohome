import XCTest
@testable import NemoCore

/// The review of 0.32.2: the rules changed in 0.33.
final class Audit033Tests: XCTestCase {
    private let me = UUID(), partner = UUID()
    private let today = LocalDate(2027, 1, 4)

    func testNames() {
        for (name, vocative, instrumental) in [
            ("Barbora", "Barboro", "Barborou"), ("Bára", "Báro", "Bárou"), ("Matěj", "Matěji", "Matějem"),
            ("Marek", "Marku", "Markem"), ("Zdeněk", "Zdeňku", "Zdeňkem"), ("Pavel", "Pavle", "Pavlem"),
            ("Petr", "Petře", "Petrem"), ("Oliver", "Olivere", "Oliverem"), ("Tomáš", "Tomáši", "Tomášem"),
            ("Jakub", "Jakube", "Jakubem"), ("Lucie", "Lucie", "Lucií"), ("Viktorie", "Viktorie", "Viktorií"),
            ("Viki", "Viki", "Viki"), ("Honza", "Honzo", "Honzou"), ("Jiří", "Jiří", "Jiřím"),
            ("Vojtěch", "Vojtěchu", "Vojtěchem"), ("Daniel", "Danieli", "Danielem"), ("Olivia", "Olivio", "Olivií"),
            ("Teta Jana", "Teta Jana", "Teta Jana"),
        ] {
            XCTAssertEqual(CzechName.vocative(name), vocative)
            XCTAssertEqual(CzechName.instrumental(name), instrumental)
        }
        XCTAssertEqual(CzechName.gender(of: "Barbora"), .female)
        XCTAssertEqual(CzechName.gender(of: "Honza"), .male)
        XCTAssertEqual(CzechName.gender(of: "Matěj"), .male)
        var m = HouseholdMember(displayName: "Saša", avatarEmoji: "🐠", colorHex: "#000000")
        XCTAssertEqual(m.past("poslal"), "poslal")
        m.gender = .female
        m.salutation = "Sašenko"
        XCTAssertEqual(m.past("poslal"), "poslala")
        XCTAssertEqual(m.addressed, "Sašenko")
    }

    func testOldMemberStillDecodes() throws {
        let m = HouseholdMember(displayName: "Bára", avatarEmoji: "🦊", colorHex: "#000000")
        let json = String(data: try JSONEncoder().encode(m), encoding: .utf8)!
        XCTAssertFalse(json.contains("genderRaw"))
        XCTAssertEqual(try JSONDecoder().decode(HouseholdMember.self, from: Data(json.utf8)), m)
    }

    func testMorningMatchesToday() {
        var p = Planner()
        let yesterday = today.adding(days: -1)
        p.addTask(TaskItem(kind: .home, title: "Vytřít", isShared: true), date: yesterday, actor: me, today: yesterday)
        p.addTask(TaskItem(kind: .reminder, title: "Zavolat mámě"), date: nil, actor: me, today: yesterday)
        p.addTask(TaskItem(kind: .reminder, title: "Zubař", assigneeIDs: [partner], isShared: true), date: today, actor: partner, today: today)
        let list = MorningMessage.build(planner: p, today: today, memberID: me, shopping: [], content: MorningContent(style: .list))
        XCTAssertEqual(list?.body, "🏡 Domov\n• Vytřít\n📝 Připomínky\n• Zavolat mámě")
        let count = MorningMessage.build(planner: p, today: today, memberID: me, shopping: [], content: MorningContent())
        XCTAssertEqual(count?.body, "Dnes tě čeká 1 úkol v domácnosti a 1 připomínka. Zvládneš to!")
    }

    func testTimedReminder() {
        var p = Planner()
        p.addTask(TaskItem(kind: .reminder, title: "Zavolat doktorovi", dueTime: TimeOfDay(14, 0), reminderOffsets: [15]),
                  date: today.adding(days: 20), actor: me, today: today)
        p.addTask(TaskItem(kind: .reminder, title: "Po půlnoci", dueTime: TimeOfDay(0, 10), reminderOffsets: [60]),
                  date: today.adding(days: 1), actor: me, today: today)
        p.addTask(TaskItem(kind: .reminder, title: "Cizí", dueTime: TimeOfDay(9, 0), assigneeIDs: [partner], isShared: true),
                  date: today, actor: partner, today: today)
        p.addTask(TaskItem(kind: .reminder, title: "Už bylo", dueTime: TimeOfDay(5, 0)), date: today, actor: me, today: today)
        var settings = NotificationSettings()
        func timed() -> [PlannedNotification] {
            NotificationPlanner.plan(planner: p, settings: settings, today: today, now: TimeOfDay(6, 0), memberID: me)
                .filter { $0.thread == "reminders" }
        }
        let plan = timed()
        XCTAssertEqual(plan.map(\.title), ["📝 Po půlnoci", "📝 Zavolat doktorovi"])
        XCTAssertEqual(plan.map(\.time), [TimeOfDay(23, 10), TimeOfDay(13, 45)])
        XCTAssertEqual(plan.map(\.day), [today, today.adding(days: 20)])
        XCTAssertEqual(plan[1].body, "Ve 14:00")
        settings.taskReminders = false
        XCTAssertTrue(timed().isEmpty)
    }

    func testEveningTimeIsConfigurable() {
        var p = Planner()
        var habit = Habit(name: "Čtení", emoji: "📚", colorHex: "#000000", recurrence: .everyDay(from: today))
        habit.timing = .evening
        p.addHabit(habit)
        var settings = NotificationSettings()
        settings.eveningHabitTime = TimeOfDay(21, 15)
        let plan = NotificationPlanner.plan(planner: p, settings: settings, today: today, now: TimeOfDay(6, 0), memberID: me, days: 1)
        XCTAssertEqual(plan.first { $0.thread == "habits" }?.time, TimeOfDay(21, 15))
    }

    func testVacationForOne() {
        var p = Planner()
        for (title, who) in [("Moje", [me]), ("Jeho", [partner]), ("Společné", [me, partner]), ("Kdokoli", [])] {
            p.addTask(TaskItem(kind: .home, title: title, assigneeIDs: who, isShared: true), date: today, actor: me, today: today)
        }
        let v = Vacation(start: today, end: today.adding(days: 3), onlyMine: true)
        XCTAssertEqual(p.startVacation(v, actor: me), 1)
        XCTAssertEqual(p.openOccurrences(on: today).count, 3)
        XCTAssertEqual(p.openOccurrences(on: v.returnDay).compactMap { p.task($0.taskID)?.title }, ["Moje"])
    }

    func testShoppingTakeOffAndRestore() {
        var items = [ShoppingItem(name: "Mléko", emoji: "🥛", category: .dairy, isOnList: true, note: "2 ks bez laktózy")]
        items[0].whenOnSale = true
        let before = items[0]
        ShoppingList.markBought(before.id, in: &items)
        XCTAssertEqual(items[0].timesBought, 1)
        ShoppingList.restore(before, in: &items)
        XCTAssertEqual(items, [before])
        ShoppingList.takeOff(before.id, in: &items)
        XCTAssertFalse(items[0].isOnList)
        XCTAssertEqual(items[0].timesBought, 0)
        XCTAssertNil(items[0].lastBoughtAt)
        XCTAssertNil(items[0].hiddenFromCatalog)
    }

    func testSun() {
        let prague = TimeZone(identifier: "Europe/Prague")!
        func at(_ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
            var c = Calendar(identifier: .gregorian); c.timeZone = prague
            return c.date(from: DateComponents(year: 2027, month: m, day: d, hour: h, minute: min))!
        }
        // Prague: 21 Dec 7:59–16:03, 21 Jun 4:54–21:13, 20 Mar 6:09–18:15.
        for (m, d, rise, set) in [(12, 21, 479, 963), (6, 21, 294, 1273), (3, 20, 369, 1095)] {
            let sun = Daylight.sun(on: at(m, d, 12), timeZone: prague)!
            XCTAssertEqual(Double(sun.rise), Double(rise), accuracy: 12)
            XCTAssertEqual(Double(sun.set), Double(set), accuracy: 12)
        }
        XCTAssertEqual(Daylight.phase(at: at(1, 2, 16), timeZone: prague), .sunset)
        XCTAssertEqual(Daylight.phase(at: at(1, 2, 18), timeZone: prague), .night)
        XCTAssertEqual(Daylight.phase(at: at(6, 21, 19), timeZone: prague), .day)
        XCTAssertEqual(Daylight.phase(at: at(6, 21, 21), timeZone: prague), .sunset)
        XCTAssertEqual(Daylight.phase(at: at(1, 2, 19), bySun: false, timeZone: prague), .sunset)
    }
}
