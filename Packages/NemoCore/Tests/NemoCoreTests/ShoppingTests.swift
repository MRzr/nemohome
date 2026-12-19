import XCTest
@testable import NemoCore

final class ShoppingTests: XCTestCase {
    func testCatalogueGuessesIconAndAisle() {
        XCTAssertEqual(GroceryCatalog.guess("rohliky").category, .bakery)
        XCTAssertEqual(GroceryCatalog.guess("Rohlík").emoji, "🥖")
        XCTAssertEqual(GroceryCatalog.guess("mléko").category, .dairy)
        XCTAssertEqual(GroceryCatalog.guess("Kuřecí prsa").category, .meat)
        XCTAssertEqual(GroceryCatalog.guess("toaletni papir").category, .drugstore)
        XCTAssertEqual(GroceryCatalog.guess("Xyzzy").category, .other)
        XCTAssertEqual(GroceryCatalog.suggestions(for: "ban", known: []).first?.name, "Banány")
    }

    func testListBuyAndRemember() {
        var items: [ShoppingItem] = []
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        let milk = ShoppingList.add("Mléko", to: &items, by: nil, now: t0)!
        ShoppingList.add("Banány", to: &items, by: nil, now: t0.addingTimeInterval(1))
        ShoppingList.add("rohlíky", to: &items, by: nil, now: t0.addingTimeInterval(2))
        // Same thing again (other spelling) doesn't duplicate.
        XCTAssertEqual(ShoppingList.add("MLEKO", to: &items, by: nil), milk)
        XCTAssertEqual(items.count, 3)
        XCTAssertEqual(items.last?.name, "Rohlíky")

        // Store order: produce, bakery, dairy.
        XCTAssertEqual(ShoppingList.aisles(items).map(\.category), [.produce, .bakery, .dairy])

        ShoppingList.markBought(milk, in: &items, now: t0.addingTimeInterval(100))
        XCTAssertEqual(ShoppingList.aisles(items).map(\.category), [.produce, .bakery])
        XCTAssertEqual(ShoppingList.recent(items, now: t0.addingTimeInterval(200)).map(\.name), ["Mléko"])
        XCTAssertEqual(items.first { $0.id == milk }?.timesBought, 1)

        // Back on the list with one tap; typing it again works too.
        ShoppingList.putBack(milk, in: &items, by: nil)
        XCTAssertTrue(items.first { $0.id == milk }!.isOnList)
        XCTAssertTrue(ShoppingList.recent(items).isEmpty)

        let text = ShoppingList.text(items)
        XCTAssertTrue(text.hasPrefix("🛒 Nákupní seznam"))
        XCTAssertTrue(text.contains("🥛 Mléčné a vejce"))
        XCTAssertTrue(text.contains("☐ 🍌 Banány"))
        XCTAssertEqual(ShoppingList.counts(items).map(\.count), [1, 1, 1])
    }

    func testSharedRecordsAndOldFiles() throws {
        let sample = SampleData.make(today: LocalDate(2026, 12, 19))
        var state = NemoState(planner: sample.planner, household: sample.household, members: sample.members,
                              rooms: sample.rooms, categories: sample.categories, notificationSettings: NotificationSettings())
        ShoppingList.add("Chléb", to: &state.shopping, by: nil)
        let records = try RecordCodec.records(from: state)
        let shopping = records.filter { $0.kind == .shopping }
        XCTAssertEqual(shopping.count, 1)
        XCTAssertTrue(shopping[0].isShared)
        XCTAssertEqual(RecordCodec.state(from: records)?.state.shopping.first?.name, "Chléb")

        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as! [String: Any]
        json.removeValue(forKey: "shopping")
        XCTAssertTrue(try JSONDecoder().decode(NemoState.self, from: JSONSerialization.data(withJSONObject: json)).shopping.isEmpty)
    }
}
