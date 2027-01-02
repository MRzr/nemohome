import XCTest
import NemoCore
@testable import NEMO_home

final class SceneTests: XCTestCase {
    /// Every place has all four times of day: the moving scene, its picture and the still strip.
    func testAllScenesAreBundled() async {
        for place in SceneEnvironment.allCases {
            for time in DayTime.allCases {
                let name = Look.sceneName(place, time)
                let scene = await SceneLoader.shared.scene(name)
                XCTAssertNotNil(scene, name)
                XCTAssertTrue(scene?.file.nodes.contains { $0.nemo == true || $0.hasNemoInside } ?? false, "Nemo is missing in \(name)")
                let strip = await SceneStrip.image(name)
                XCTAssertNotNil(strip, name)
            }
        }
    }

    /// On wide screens the landscape goes on at both sides, without Nemo and without repeating itself.
    func testEverySceneHasSides() async {
        for place in SceneEnvironment.allCases {
            for time in DayTime.allCases {
                let name = Look.sceneName(place, time)
                let sides = await SceneLoader.shared.sides(name)
                XCTAssertNotNil(sides, name)
                for side in [sides?.left, sides?.right] {
                    XCTAssertFalse(side?.file.nodes.contains { $0.nemo == true || $0.hasNemoInside } ?? true, name)
                    XCTAssertTrue(side?.file.nodes.contains { $0.once == true } ?? false, name)
                }
            }
        }
    }

    func testTimesOfDay() {
        let bySun = UserDefaults.shared.object(forKey: DayTime.sunKey)
        defer { UserDefaults.shared.set(bySun, forKey: DayTime.sunKey) }
        let day = LocalDate(2027, 1, 2)
        UserDefaults.shared.set(false, forKey: DayTime.sunKey)
        XCTAssertEqual([4, 5, 9, 10, 17, 18, 20, 21, 23, 0].map { DayTime.at(day.at(hour: $0, minute: 0)) },
                       [.noc, .rano, .rano, .den, .den, .zapad, .zapad, .noc, .noc, .noc])
        // Every change lands in the time of day that it announces.
        for on in [true, false] {
            UserDefaults.shared.set(on, forKey: DayTime.sunKey)
            XCTAssertEqual(DayTime.changes(after: day.at(hour: 0, minute: 0), days: 1).map(DayTime.at), DayTime.allCases)
        }
    }

    func testSerifIsBundled() {
        Look.registerFonts()
        XCTAssertNotNil(UIFont(name: "InstrumentSerif-Regular", size: 20))
    }

    /// Text in the colours of every time of day can be read on the page, on cards and on rows in them.
    func testColoursOfTextAreReadable() {
        func rgb(_ v: UInt32) -> Contrast.RGB {
            (Double((v >> 16) & 0xFF) / 255, Double((v >> 8) & 0xFF) / 255, Double(v & 0xFF) / 255)
        }
        for time in DayTime.allCases {
            let look = LookPalette.of(time)
            for surface in [look.top, look.bottom, look.card, look.inset] {
                for text in [look.text, look.muted, look.accent] {
                    XCTAssertGreaterThanOrEqual(Contrast.ratio(rgb(text), rgb(surface)), Contrast.smallText,
                                                "\(time): \(String(text, radix: 16)) on \(String(surface, radix: 16))")
                }
            }
            XCTAssertGreaterThanOrEqual(Contrast.ratio(rgb(look.onSelected), rgb(look.selected)), Contrast.smallText)
            XCTAssertGreaterThanOrEqual(Contrast.ratio(rgb(look.ink), rgb(look.peach)), Contrast.smallText)
        }
    }
}
