import XCTest
@testable import NemoCore

final class LoyaltyCardTests: XCTestCase {
    func testEAN13Modules() {
        // 4006381333931 is a well-known valid EAN-13.
        let bars = EAN.modules("4006381333931")
        XCTAssertEqual(bars?.count, 95)
        XCTAssertEqual(bars?.prefix(3), [true, false, true])
        XCTAssertNil(EAN.modules("4006381333932"), "wrong check digit")
        XCTAssertEqual(EAN.modules("96385074")?.count, 67)
        XCTAssertEqual(EAN.checkDigit([4, 0, 0, 6, 3, 8, 1, 3, 3, 3, 9, 3]), 1)
    }

    func testStoreGuessFromPhotoText() {
        XCTAssertEqual(LoyaltyStores.guess(in: ["Moje", "ALBERT", "1234 5678"])?.name, "Albert")
        XCTAssertEqual(LoyaltyStores.guess(in: ["Tesco Clubcard"])?.name, "Tesco")
        XCTAssertNil(LoyaltyStores.guess(in: ["Albertina"]), "whole words only")
        XCTAssertEqual(LoyaltyStores.guess(in: ["TESCOMA"])?.name, "Tescoma")
        XCTAssertEqual(LoyaltyStores.guess(in: ["Dr.Max"])?.category, .pharmacy)
        XCTAssertEqual(LoyaltyStores.color(for: "Lidl Plus"), "#0050AA")
    }

    func testCardFindsItsShopByName() {
        XCTAssertEqual(LoyaltyCard(name: "Lidl Plus").store?.name, "Lidl")
        XCTAssertEqual(LoyaltyCard(name: "DM").store?.name, "dm")
        XCTAssertEqual(LoyaltyCard(name: "Dr. Max").store?.name, "Dr.Max")
        XCTAssertEqual(LoyaltyCard(name: "Rohlík").store?.name, "Rohlik")
        XCTAssertEqual(LoyaltyCard(name: "Action").store?.name, "Action")
        XCTAssertNil(LoyaltyCard(name: "Květinářství Růža").store)
        XCTAssertNil(LoyaltyStores.guess(in: ["Call to action", "500 dm"]), "common words on a photo are not a shop")
    }

    /// A logo named in the list but missing in the app would leave an empty white plate.
    func testEveryLogoIsInTheApp() {
        var repo = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { repo.deleteLastPathComponent() }
        let assets = repo.appendingPathComponent("NemoHome/Resources/Assets.xcassets")
        let logos = LoyaltyStores.all.compactMap(\.logo)
        XCTAssertFalse(logos.isEmpty)
        for logo in logos {
            let file = assets.appendingPathComponent("\(logo).imageset/logo.png")
            XCTAssertTrue(FileManager.default.fileExists(atPath: file.path), "\(logo) is missing")
        }
    }

    func testTextOnTheCardColourStaysReadable() {
        XCTAssertTrue(LoyaltyCard(name: "Billa", colorHex: "#FFD400").needsDarkText(lightenedBy: 0.28))
        XCTAssertFalse(LoyaltyCard(name: "Sephora", colorHex: "#000000").needsDarkText(lightenedBy: 0.28))
    }

    func testCanDrawCode() {
        XCTAssertTrue(LoyaltyCard(name: "A", code: "4006381333931", symbology: .ean13).canDrawCode)
        XCTAssertFalse(LoyaltyCard(name: "A", code: "123", symbology: .ean13).canDrawCode)
        XCTAssertTrue(LoyaltyCard(name: "A", code: "ABC-123", symbology: .code128).canDrawCode)
        XCTAssertFalse(LoyaltyCard(name: "A", code: "x", symbology: .other).canDrawCode)
    }

    func testNearestPlacesWinWhenOverTheLimit() {
        let prague = LoyaltyCard.Place(name: "Albert Praha", latitude: 50.08, longitude: 14.43)
        let brno = LoyaltyCard.Place(name: "Albert Brno", latitude: 49.19, longitude: 16.61)
        let card = LoyaltyCard(name: "Albert", places: [brno, prague])
        let watched = LoyaltyCard.placesToWatch([card], nearLatitude: 50.07, longitude: 14.42, limit: 1)
        XCTAssertEqual(watched.map(\.place.name), ["Albert Praha"])
        XCTAssertLessThan(prague.distance(toLatitude: 50.07, longitude: 14.42), 2_000)
    }

    func testCardsSurviveStorageRoundTrip() throws {
        let sample = SampleData.make(today: LocalDate(2026, 12, 20))
        var state = NemoState(planner: sample.planner, household: sample.household, members: sample.members,
                              rooms: sample.rooms, categories: sample.categories,
                              notificationSettings: NotificationSettings())
        state.loyaltyCards = [LoyaltyCard(name: "Billa", code: "4006381333931", symbology: .ean13,
                                          photo: Data([1, 2, 3]),
                                          places: [.init(name: "Billa Vinohrady", latitude: 50.07, longitude: 14.44)])]
        let records = try RecordCodec.records(from: state)
        XCTAssertTrue(records.contains { $0.kind == .loyaltyCard && $0.isShared })
        let back = RecordCodec.state(from: records)?.state
        XCTAssertEqual(back?.loyaltyCards, state.loyaltyCards)

        // A card kept to oneself goes to the private database.
        state.loyaltyCards[0].shared = false
        XCTAssertTrue(try RecordCodec.records(from: state).contains { $0.kind == .loyaltyCard && !$0.isShared })
    }
}
