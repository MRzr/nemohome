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
        XCTAssertEqual(byName["Cibule"], "2 ks + 2 ks")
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
}
