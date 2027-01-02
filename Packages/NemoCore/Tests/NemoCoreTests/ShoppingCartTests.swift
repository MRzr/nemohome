import XCTest
@testable import NemoCore

final class ShoppingCartTests: XCTestCase {
    func testBoughtGoesStraightToRecent() {
        var items: [ShoppingItem] = []
        let me = UUID()
        let milk = ShoppingList.add("mléko", to: &items, by: me)!
        let bread = ShoppingList.add("chléb", to: &items, by: me)!
        ShoppingList.markBought(milk, in: &items)
        XCTAssertEqual(ShoppingList.aisles(items).flatMap { $0.items.map(\.id) }, [bread])
        XCTAssertTrue(ShoppingList.cart(items).isEmpty)
        XCTAssertEqual(ShoppingList.recent(items).map(\.id), [milk])
        // Tapped by mistake: back from recent.
        ShoppingList.putBack(milk, in: &items, by: me)
        XCTAssertTrue(ShoppingList.recent(items).isEmpty)
    }

    func testWaitsForSaleIsStoredAndClearedWhenBought() throws {
        var items: [ShoppingItem] = []
        let coffee = ShoppingList.add("Káva", note: "1 kg", to: &items, by: nil)!
        items[0].waitsForSale = true
        let stored = try JSONDecoder().decode(ShoppingItem.self, from: JSONEncoder().encode(items[0]))
        XCTAssertTrue(stored.waitsForSale)
        XCTAssertTrue(ShoppingList.text(items).contains("Káva (1 kg, až bude ve slevě)"))
        ShoppingList.markBought(coffee, in: &items)
        ShoppingList.putBack(coffee, in: &items, by: nil)
        XCTAssertFalse(items[0].waitsForSale)
        XCTAssertFalse(ShoppingList.text(items).contains("slevě"))
    }

    func testAmountIsClearedWhenBought() {
        var items: [ShoppingItem] = []
        let milk = ShoppingList.add("Mléko", note: "2 ks, bez laktózy", to: &items, by: nil)!
        ShoppingList.markBought(milk, in: &items)
        ShoppingList.putBack(milk, in: &items, by: nil)
        XCTAssertEqual(items[0].note, "bez laktózy")

        for note in ["", "2×", "2x", "3", "500 g", "0,5 kg", "1/2 l", "2-3 ks", "1 balení", "cca 130 g", "2 ks + 100 g"] {
            XCTAssertEqual(ShoppingQuantity.withoutAmount(note), "", note)
        }
        XCTAssertEqual(ShoppingQuantity.withoutAmount("1 l bez laktózy"), "bez laktózy")
        XCTAssertEqual(ShoppingQuantity.withoutAmount("bio, 500 g"), "bio")
        XCTAssertEqual(ShoppingQuantity.withoutAmount("2 velké"), "velké")
        for note in ["3,5 % tuku", "3,5% tuku", "bez laktózy, bio", "pro Matěje"] {
            XCTAssertEqual(ShoppingQuantity.withoutAmount(note), note)
        }
    }

    func testQuantityPresetsAndSteps() {
        XCTAssertEqual(ShoppingQuantity.apply(preset: "500 g", to: "2× bez laktózy"), "500 g bez laktózy")
        XCTAssertEqual(ShoppingQuantity.step("500 g", by: 1), "600 g")
        XCTAssertEqual(ShoppingQuantity.step("2×", by: -1), "1×")
        XCTAssertEqual(ShoppingQuantity.step("1×", by: -1), "")
        XCTAssertEqual(ShoppingQuantity.step("bez laktózy", by: 1), "2× bez laktózy")
        XCTAssertEqual(ShoppingQuantity.step("1 kg", by: 1), "2 kg")
        XCTAssertEqual(ShoppingQuantity.parse("3 balení").unit, "balení")
        XCTAssertNil(ShoppingQuantity.parse("bio").amount)
    }

    func testNewsWhenSomeoneElseAdds() {
        let me = UUID(), partner = UUID()
        let members = [HouseholdMember(id: me, displayName: "Barbora", avatarEmoji: "🐠", colorHex: "#F28C38"),
                       HouseholdMember(id: partner, displayName: "Matěj", avatarEmoji: "🐳", colorHex: "#60A5FA")]
        let old = NemoState(planner: Planner(), household: Household(name: "Doma", ownerMemberID: me), members: members,
                            rooms: [], categories: [], notificationSettings: NotificationSettings())
        var new = old
        ShoppingList.add("Mléko", to: &new.shopping, by: partner)
        ShoppingList.add("Rohlíky", to: &new.shopping, by: partner)
        ShoppingList.add("Káva", to: &new.shopping, by: me)
        let news = HouseholdNews.items(old: old, new: new, me: me, settings: NotificationSettings())
        XCTAssertEqual(news.count, 1)
        XCTAssertEqual(news.first?.body, "Matěj přidává: Mléko a Rohlíky.")
        XCTAssertEqual(news.first?.quiet, true)
        var off = NotificationSettings()
        off.shoppingAdds = false
        XCTAssertTrue(HouseholdNews.items(old: old, new: new, me: me, settings: off).isEmpty)
    }
}
