import XCTest
@testable import NemoCore

final class ShopPresenceTests: XCTestCase {
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    func testListShowsOnlyWhileAtTheShop() {
        let albert = ShopPresence(shopName: "Albert", regionID: "a", enteredAt: start)
        XCTAssertTrue(albert.isActive(at: start.addingTimeInterval(600)))
        XCTAssertFalse(albert.isActive(at: start.addingTimeInterval(ShopPresence.maxStay + 1)))

        let timeline = ShopPresence.timeline(albert, now: start.addingTimeInterval(60))
        XCTAssertEqual(timeline.count, 2)
        XCTAssertEqual(timeline[0].shop?.shopName, "Albert")
        XCTAssertNil(timeline[1].shop)
        XCTAssertEqual(timeline[1].date, albert.expiresAt)

        // Not at a shop, or the stay ran out: nothing on the lock screen.
        XCTAssertNil(ShopPresence.timeline(nil, now: start)[0].shop)
        XCTAssertNil(ShopPresence.timeline(albert, now: start.addingTimeInterval(3 * 3600))[0].shop)
    }

    func testLeavingAnotherShopKeepsThisOne() {
        let albert = ShopPresence(shopName: "Albert", regionID: "a", enteredAt: start)
        XCTAssertEqual(ShopPresence.leaving("b", current: albert), albert)
        XCTAssertNil(ShopPresence.leaving("a", current: albert))
    }

    func testStoredForTheWidget() {
        let albert = ShopPresence(shopName: "Albert", regionID: "a", enteredAt: start)
        ShopPresence.current = albert
        XCTAssertEqual(ShopPresence.current, albert)
        ShopPresence.current = nil
        XCTAssertNil(ShopPresence.current)
    }
}
