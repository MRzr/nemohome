import XCTest
@testable import NemoCore

final class ShoppingImportTests: XCTestCase {
    func testCookidooListWithHeadingsAmountsAndDuplicates() {
        let text = """
        Nákupní seznam

        Ovoce a zelenina
        • 300 g mrkve
        • 2 cibule
        • česnek (2 stroužky)
        Mléčné výrobky
        • Máslo 100 g
        • 200 ml smetany na vaření
        • Mouka hladká
        500 g
        • 2 cibule
        ✓ Sůl
        https://cookidoo.cz/shopping
        """
        let lines = ShoppingImport.parse(text)
        let byName = Dictionary(uniqueKeysWithValues: lines.map { ($0.name, $0.note) })
        XCTAssertEqual(byName["Mrkev"], "300 g")
        XCTAssertEqual(byName["Cibule"], "4 ks")
        XCTAssertEqual(byName["Česnek"], "2 stroužky")
        XCTAssertEqual(byName["Máslo"], "100 g")
        XCTAssertEqual(byName["Hladká mouka"] ?? byName["Mouka hladká"], "500 g")
        XCTAssertNil(byName["Sůl"])
        XCTAssertFalse(lines.contains { $0.name.lowercased().contains("seznam") || $0.name.contains("Ovoce") })
        XCTAssertEqual(lines.count, 6, "\(lines)")
    }

    func testPlainLinesAndNumberedList() {
        let lines = ShoppingImport.parse("1. rajčata\n2. špetka cukru\n- [ ] olivový olej, extra panenský")
        XCTAssertEqual(lines.map(\.name), ["Rajčata", "Cukr", "Olivový olej"])
        XCTAssertEqual(lines[1].note, "špetka")
        XCTAssertEqual(lines[2].note, "extra panenský")
    }

    func testGramsWithoutSpaceAndAmountsAddedUp() {
        let lines = ShoppingImport.parse("300g malin\n200 g malin\n0,5 kg mouky\n600 g mouky")
        XCTAssertEqual(lines.first?.name, "Maliny")
        XCTAssertEqual(lines.first?.note, "500 g")
        XCTAssertEqual(lines.last?.note, "1,1 kg")
        XCTAssertEqual(ShoppingQuantity.sum("2 lžíce", "100 g"), "cca 130 g")
        XCTAssertEqual(ShoppingQuantity.sum("2 ks", "100 g"), "2 ks + 100 g")
        XCTAssertEqual(ShoppingQuantity.sum("2 lžíce", "1 lžíce"), "3 lžíce")
        XCTAssertEqual(ShoppingQuantity.sum("300 g, na posypání", "200 g"), "500 g, na posypání")
        XCTAssertEqual(ShoppingQuantity.sum("", "1 l"), "1 l")
        XCTAssertEqual(ShoppingQuantity.sum("2×", "3 ks"), "5 ks")
    }

    func testImportAddsToWhatIsAlreadyOnTheList() {
        var items: [ShoppingItem] = []
        ShoppingList.add("Maliny", note: "200 g", to: &items, by: nil)
        ShoppingList.addSumming("Maliny", note: "300 g", to: &items, by: nil)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].note, "500 g")
        // Bought earlier (not on the list): the old note doesn't count.
        ShoppingList.markBought(items[0].id, in: &items)
        ShoppingList.addSumming("Maliny", note: "100 g", to: &items, by: nil)
        XCTAssertEqual(items[0].note, "100 g")
        XCTAssertTrue(items[0].isOnList)
    }

    func testEnglishListIsTranslatedAndConvertedToMetric() {
        let lines = ShoppingImport.parse("""
        2 cups all-purpose flour
        8 oz cream cheese
        1 lb ground beef
        3 large ripe tomatoes
        2 cloves garlic, minced
        1 1/2 tbsp olive oil
        Fresh raspberries
        """)
        let byName = Dictionary(uniqueKeysWithValues: lines.map { ($0.name, $0.note) })
        XCTAssertEqual(byName["Hladká mouka"], "480 ml")
        XCTAssertEqual(byName["Žervé"], "230 g")
        XCTAssertEqual(byName["Mleté maso"], "450 g")
        XCTAssertEqual(byName["Rajčata"], "3 ks")
        XCTAssertEqual(byName["Česnek"], "2 stroužky, minced")
        XCTAssertEqual(byName["Olivový olej"], "2 lžíce")
        XCTAssertNotNil(byName["Maliny"])
    }

    func testRealCookidooExport() {
        let text = """
        KONZERVOVANÉ VÝROBKY
        400 gramů sekaných rajčat v plechovce
        KOŘENÍ & OCHUCOVADLA
        1 čajová lžička mleté papriky
        0.5 čajové lžičky mletého černého pepře
        1 čajová lžička soli
        1 zeleninový bujón (pro 0,5 l vody)
        MLÉČNÉ VÝROBKY VČETNĚ MÁSLA
        50 gramů parmazánu
        NÁPOJE (TEKUTINY A ALKOHOLICKÉ NÁPOJE)
        350 gramů vody
        OBILOVINY A SUŠENÉ LUŠTĚNINY
        """
        let lines = ShoppingImport.parse(text)
        let byName = Dictionary(uniqueKeysWithValues: lines.map { ($0.name, $0.note) })
        XCTAssertFalse(lines.contains { $0.name.uppercased() == $0.name }, "\(lines)")
        XCTAssertEqual(byName["Rajčata"], "400 g")
        XCTAssertEqual(byName["Paprika mletá"], "1 lžička")
        XCTAssertEqual(byName["Pepř"], "0,5 lžička")
        XCTAssertEqual(byName["Sůl"], "1 lžička")
        XCTAssertEqual(byName["Parmazán"], "50 g")
        XCTAssertEqual(byName["Voda"], "350 g")
        XCTAssertEqual(lines.count, 7, "\(lines)")
    }

    func testCreamsBreadAndMushrooms() {
        let lines = ShoppingImport.parse("""
        200 gramů smetany ke šlehání
        100 mililitrů smetany na vaření
        50 gramů staršího pečiva
        300 gramů hub
        """)
        XCTAssertEqual(lines.map(\.name), ["Šlehačka", "Smetana na vaření", "Pečivo", "Houby"])
        XCTAssertEqual(lines.map(\.note), ["200 g", "100 ml", "50 g", "300 g"])
        XCTAssertEqual(GroceryCatalog.guess("Houby").emoji, "🍄")
    }
}
