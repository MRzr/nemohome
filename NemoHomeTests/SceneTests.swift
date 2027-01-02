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

    /// On wide screens the scene is continued by mirrored copies: only one sun, moon and Nemo.
    func testOnlyOneSunOnWideScreens() async {
        for place in [SceneEnvironment.zatoka, .jezero] {
            for time in DayTime.allCases {
                let scene = await SceneLoader.shared.scene(Look.sceneName(place, time))
                let marked = scene?.file.nodes.contains { $0.once == true } ?? false
                XCTAssertTrue(scene?.sides != nil || marked, Look.sceneName(place, time))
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
