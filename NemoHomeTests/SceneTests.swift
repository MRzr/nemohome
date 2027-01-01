import XCTest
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

    func testTimesOfDay() {
        XCTAssertEqual([4, 5, 9, 10, 17, 18, 20, 21, 23, 0].map(DayTime.at(hour:)),
                       [.noc, .rano, .rano, .den, .den, .zapad, .zapad, .noc, .noc, .noc])
    }

    func testSerifIsBundled() {
        Look.registerFonts()
        XCTAssertNotNil(UIFont(name: "InstrumentSerif-Regular", size: 20))
    }
}
