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

    func testUnknownThingsGetAGuessedAisleAndIcon() {
        // A word of a longer name that is in the catalogue: the noun wins over the adjective.
        XCTAssertEqual(GroceryCatalog.guess("Jahodový jogurt Activia").category, .dairy)
        XCTAssertEqual(GroceryCatalog.guess("Čokoládové mléko").emoji, "🥛")
        XCTAssertEqual(GroceryCatalog.guess("Sýr Gouda plátky").category, .deli)
        // Word roots for things that are not in the catalogue at all.
        XCTAssertEqual(GroceryCatalog.guess("Bezlepkové těstoviny").category, .pantry)
        XCTAssertEqual(GroceryCatalog.guess("Granule pro kočku").category, .other)
        XCTAssertEqual(GroceryCatalog.guess("Toaletní papír Zewa").category, .drugstore)
        XCTAssertEqual(GroceryCatalog.guess("Vepřový řízek").category, .meat)
        XCTAssertEqual(GroceryCatalog.guess("Mražené maliny").category, .frozen)
        XCTAssertEqual(GroceryCatalog.guess("Mražené maliny").emoji, "🫐")
        XCTAssertEqual(GroceryCatalog.guess("Pleťový krém").category, .drugstore)
        XCTAssertEqual(GroceryCatalog.guess("Kapsle do pračky").category, .household)
        XCTAssertEqual(GroceryCatalog.guess("Rybíz").category, .produce)
        XCTAssertEqual(GroceryCatalog.guess("Rybí filé").category, .meat)
        // Nothing to go on: still the cart, so an AI may be asked.
        XCTAssertTrue(GroceryCatalog.isUnknown("Xyzzy"))
        XCTAssertFalse(GroceryCatalog.isUnknown("Mléko"))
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
        ShoppingList.clearCart(&items)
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

final class ShoppingDictationTests: XCTestCase {
    func testNotesAndDictation() {
        XCTAssertEqual(ShoppingList.splitNote("mléko, 2 ks, bez laktózy").note, "2 ks, bez laktózy")
        XCTAssertEqual(ShoppingList.splitNote("mléko").name, "mléko")

        let parsed = ShoppingList.parseDictation("Dvě mléka, rohlíky a banány a pak taky kávu. 2 kila mouky")
        XCTAssertEqual(parsed.map(\.name), ["Mléko", "Rohlíky", "Banány", "Káva", "Mouka"])
        XCTAssertEqual(parsed.map(\.note), ["2 ks", "", "", "", "2 kg"])

        var items: [ShoppingItem] = []
        for p in parsed { ShoppingList.add(p.name, note: p.note, to: &items, by: nil) }
        XCTAssertEqual(items.first?.note, "2 ks")
        XCTAssertEqual(items.first?.category, .dairy)
        // Re-adding without a note keeps the old note.
        ShoppingList.add("Mléko", note: "", to: &items, by: nil)
        XCTAssertEqual(items.first?.note, "2 ks")
    }

    func testDictationWholeSentenceWithoutPauses() {
        let a = ShoppingList.parseDictation("chci koupit tuňáka rýži dvě mléka")
        XCTAssertEqual(a.map(\.name), ["Tuňák", "Rýže", "Mléko"])
        XCTAssertEqual(a.map(\.note), ["", "", "2 ks"])
        let b = ShoppingList.parseDictation("potřebuju rohlíky máslo šunku sýr")
        XCTAssertEqual(b.map(\.name), ["Rohlíky", "Máslo", "Šunka", "Sýr"])
        let c = ShoppingList.parseDictation("mléko bez laktózy banány 2 kila mouky")
        XCTAssertEqual(c.map(\.name), ["Mléko", "Banány", "Mouka"])
        XCTAssertEqual(c.map(\.note), ["bez laktózy", "", "2 kg"])
        let d = ShoppingList.parseDictation("jablka dobrý čaj a chleba")
        XCTAssertEqual(d.map(\.name), ["Jablka", "Dobrý čaj", "Chléb"])
    }

    func testDictationSplitsRunOnAndFixesMishearing() {
        let parsed = ShoppingList.parseDictation("potřebuju mléko chleba vejce a jogurd")
        XCTAssertEqual(parsed.map(\.name), ["Mléko", "Chléb", "Vejce", "Jogurt"])
        XCTAssertEqual(GroceryCatalog.editDistance("jogurd", "jogurt"), 1)
        XCTAssertEqual(GroceryCatalog.editDistance("ab", "ba"), 1)
        // Unknown words stay together as one thing.
        XCTAssertEqual(ShoppingList.parseDictation("modrý papír na dárky").map(\.name), ["Modrý papír na dárky"])
    }

    func testDictationLeadInAndWordForms() {
        let parsed = ShoppingList.parseDictation("Chci koupit tuňáka, rýži a 2 mléka")
        XCTAssertEqual(parsed.map(\.name), ["Tuňák", "Rýže", "Mléko"])
        XCTAssertEqual(parsed.map(\.note), ["", "", "2 ks"])

        let own = ShoppingItem(name: "Kombucha", emoji: "🫖", category: .drinks, isOnList: false)
        let more = ShoppingList.parseDictation("potřebuju ještě kombuchu a dvě hladké mouky", known: [own])
        XCTAssertEqual(more.map(\.name), ["Kombucha", "Hladká mouka"])
        XCTAssertEqual(more.map(\.note), ["", "2 ks"])
    }
}

final class GroceryAisleTests: XCTestCase {
    func testCatalogueIsRichAndUnique() {
        XCTAssertGreaterThan(GroceryCatalog.entries.count, 300)
        let keys = GroceryCatalog.entries.map { ShoppingItem.key($0.name) }
        XCTAssertEqual(Set(keys).count, keys.count, "duplicate catalogue names")
        for category in GroceryCategory.allCases {
            XCTAssertFalse(GroceryCatalog.aisle(category, known: []).isEmpty, "\(category) is empty")
        }
    }

    func testDeletedCatalogueItemStaysAwayUntilAddedAgain() {
        let diapers = GroceryCatalog.entries.first { $0.name == "Plenky" }!
        var items: [ShoppingItem] = []
        ShoppingList.hide(name: diapers.name, emoji: diapers.emoji, category: diapers.category, in: &items)
        XCTAssertFalse(GroceryCatalog.aisle(diapers.category, known: items).contains { $0.name == "Plenky" })
        XCTAssertFalse(GroceryCatalog.suggestions(for: "plen", known: items).contains { $0.name == "Plenky" })
        XCTAssertEqual(ShoppingList.hidden(items).map(\.name), ["Plenky"])
        // Adding it by name brings it back.
        ShoppingList.add("plenky", to: &items, by: nil)
        XCTAssertTrue(ShoppingList.hidden(items).isEmpty)
        XCTAssertTrue(GroceryCatalog.aisle(diapers.category, known: items).contains { $0.name == "Plenky" })

        // The household's own thing is simply removed.
        items.append(ShoppingItem(name: "Kombucha", emoji: "🫖", category: .drinks, isOnList: false))
        ShoppingList.hide(name: "Kombucha", emoji: "🫖", category: .drinks, in: &items)
        XCTAssertFalse(items.contains { $0.name == "Kombucha" })
    }

    func testCustomItemShowsFirstInItsAisle() {
        let custom = ShoppingItem(name: "Kombucha", emoji: "🫖", category: .drinks, isOnList: false)
        let drinks = GroceryCatalog.aisle(.drinks, known: [custom])
        XCTAssertEqual(drinks.first?.name, "Kombucha")
        XCTAssertEqual(drinks.first?.emoji, "🫖")
        XCTAssertFalse(GroceryCatalog.aisle(.other, known: [custom]).contains { $0.name == "Kombucha" })
    }

    func testMovedBuiltInLeavesItsOldAisle() {
        let moved = ShoppingItem(name: "Tofu", emoji: "🌱", category: .deli, isOnList: false)
        XCTAssertFalse(GroceryCatalog.aisle(.meat, known: [moved]).contains { $0.name == "Tofu" })
        XCTAssertTrue(GroceryCatalog.aisle(.deli, known: [moved]).contains { $0.name == "Tofu" && $0.emoji == "🌱" })
        XCTAssertEqual(GroceryCatalog.aisle(.deli, known: [moved]).filter { $0.name == "Tofu" }.count, 1)
    }

    func testRenamedBuiltInReplacesTheOriginal() {
        let renamed = ShoppingItem(name: "Rohlíčky", emoji: "🥐", category: .bakery, isOnList: false, catalogName: "Rohlíky")
        let bakery = GroceryCatalog.aisle(.bakery, known: [renamed])
        XCTAssertFalse(bakery.contains { $0.name == "Rohlíky" })
        XCTAssertEqual(bakery.filter { $0.name == "Rohlíčky" }.count, 1)
        XCTAssertEqual(bakery.first { $0.name == "Rohlíčky" }?.emoji, "🥐")
    }
}

final class SpicesAisleTests: XCTestCase {
    func testCatalogueAndGuesses() {
        XCTAssertEqual(GroceryCatalog.guess("Sůl").category, .spices)
        XCTAssertEqual(GroceryCatalog.guess("Hořčice").category, .spices)
        XCTAssertEqual(GroceryCatalog.guess("Kari koření jemné").category, .spices)
        XCTAssertEqual(GroceryCatalog.guess("Sůl do myčky").category, .household)
        XCTAssertEqual(GroceryCatalog.guess("Těstoviny").category, .pantry)
        // Store order: right after Trvanlivé.
        let order = GroceryCategory.allCases
        XCTAssertEqual(order.firstIndex(of: .spices), order.firstIndex(of: .pantry)! + 1)
    }

    func testOlderAppsStillReadSpices() throws {
        let item = ShoppingItem(name: "Kmín", emoji: "🧂", category: .spices)
        let data = try JSONEncoder().encode(item)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["category"] as? String, "pantry")
        XCTAssertEqual(json["aisle"] as? String, "spices")
        XCTAssertEqual(try JSONDecoder().decode(ShoppingItem.self, from: data).category, .spices)
        // Ordinary aisles are written as before, with no extra key.
        let milk = try JSONSerialization.jsonObject(with: JSONEncoder().encode(
            ShoppingItem(name: "Mléko", emoji: "🥛", category: .dairy))) as? [String: Any]
        XCTAssertEqual(milk?["category"] as? String, "dairy")
        XCTAssertNil(milk?["aisle"])
    }

    func testExistingItemsMoveOnce() {
        var items = [ShoppingItem(name: "Pepř", emoji: "🧂", category: .pantry),
                     ShoppingItem(name: "Moje koření", emoji: "🧂", category: .pantry, catalogName: "Koření"),
                     ShoppingItem(name: "Rýže", emoji: "🍚", category: .pantry),
                     ShoppingItem(name: "Kečup", emoji: "🥫", category: .other)]
        XCTAssertEqual(ShoppingList.moveSpicesToOwnAisle(&items).count, 2)
        XCTAssertEqual(items.map(\.category), [.spices, .spices, .pantry, .other])
        XCTAssertTrue(ShoppingList.moveSpicesToOwnAisle(&items).isEmpty)
    }
}
