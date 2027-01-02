import XCTest
@testable import NemoCore

final class MorningMessageTests: XCTestCase {
    private let me = UUID()
    private let today = LocalDate(2026, 12, 19)

    private func planner() -> Planner {
        var planner = Planner()
        let now = today.at(hour: 6, minute: 0)
        for name in ["Čtení", "Vitamíny"] {
            planner.addHabit(Habit(name: name, emoji: "⭐️", colorHex: "#000000", recurrence: .everyDay(from: today)))
        }
        planner.addTask(TaskItem(kind: .home, title: "Vytřít"), date: today, actor: me, now: now)
        planner.addTask(TaskItem(kind: .reminder, title: "Lékař"), date: today, actor: me, now: now)
        return planner
    }

    private let shopping = [ShoppingItem(name: "Mléko", emoji: "🥛", category: .dairy),
                            ShoppingItem(name: "Rohlíky", emoji: "🥖", category: .bakery),
                            ShoppingItem(name: "Káva", emoji: "☕️", category: .pantry, isOnList: false)]

    func testCountOnlyChosenKinds() {
        let content = MorningContent(habits: true, home: false, reminders: false, shopping: true, style: .count)
        let message = MorningMessage.build(planner: planner(), today: today, memberID: me, shopping: shopping, content: content)
        XCTAssertEqual(message?.body, "Dnes tě čekají 2 návyky. Zvládneš to! V nákupním seznamu jsou 2 položky.")
    }

    func testListStyle() {
        let content = MorningContent(habits: true, home: true, reminders: true, shopping: true, style: .list)
        let body = MorningMessage.build(planner: planner(), today: today, memberID: me, shopping: shopping, content: content)?.body
        XCTAssertEqual(body, "🌿 Návyky\n• Čtení\n• Vitamíny\n🏡 Domov\n• Vytřít\n📝 Připomínky\n• Lékař\n🛒 Nákup\n• Rohlíky\n• Mléko")
    }

    func testListMergesRepeatedNames() {
        XCTAssertEqual(MorningMessage.bulleted(["Uklidit", "Vytřít", "Uklidit", "Uklidit"]),
                       ["• Uklidit (3×)", "• Vytřít"])
    }

    func testNothingChosenMeansNoNotification() {
        let content = MorningContent(habits: false, home: false, reminders: false, shopping: true)
        XCTAssertNil(MorningMessage.build(planner: planner(), today: today, memberID: me, shopping: [], content: content))
        var settings = NotificationSettings()
        settings.morning = content
        let plan = NotificationPlanner.plan(planner: planner(), settings: settings, today: today, now: TimeOfDay(6, 0),
                                            memberID: me, shopping: [], days: 1)
        XCTAssertFalse(plan.contains { $0.id.hasPrefix("nemo-plan-morning") })
    }

    func testOldSettingsDecodeWithDefaults() throws {
        var old = NotificationSettings()
        old.morningContent = nil
        let data = try JSONEncoder().encode(old)
        let decoded = try JSONDecoder().decode(NotificationSettings.self, from: data)
        XCTAssertEqual(decoded.morning, MorningContent())
    }
}
