import SwiftUI
import UIKit
import CoreText

/// Where Nemo lives. Picked in Nastavení › Vzhled; every place has its own four times of day.
enum SceneEnvironment: String, CaseIterable, Identifiable {
    case zatoka, utes, jezirko, jezero
    var id: String { rawValue }

    var title: String {
        switch self {
        case .zatoka: return "Zátoka"
        case .utes: return "Útes"
        case .jezirko: return "Jezírko"
        case .jezero: return "Horské jezero"
        }
    }
}

/// The time of day the scene and the app's colours follow.
enum DayTime: String, CaseIterable, Identifiable {
    case rano, den, zapad, noc
    var id: String { rawValue }

    var title: String {
        switch self {
        case .rano: return "Ráno"
        case .den: return "Den"
        case .zapad: return "Západ"
        case .noc: return "Noc"
        }
    }

    /// Morning 5–10, day 10–18, sunset 18–21, night 21–5 (the greeting changes at the same hours).
    static func at(hour: Int) -> DayTime {
        switch hour {
        case 5..<10: return .rano
        case 10..<18: return .den
        case 18..<21: return .zapad
        default: return .noc
        }
    }
}

/// Surface colours for one time of day.
struct LookPalette {
    let top, bottom, card, inset, line, text, muted, accent, selected, onSelected, peach, ink, warm, sky: UInt32
    /// Gradients of the habit cards (top, bottom).
    let habits: [(UInt32, UInt32)]

    static let morning = LookPalette(
        top: 0xCFE2C5, bottom: 0xE6EEDA, card: 0xFBF8EC, inset: 0xEEF0DC, line: 0xB9C8A8, text: 0x22332A, muted: 0x56685B,
        accent: 0x3A6A48, selected: 0x1F3527, onSelected: 0xF6F8EA, peach: 0xF2C9A4, ink: 0x22302A, warm: 0x8F4F26,
        sky: 0xBFD9DC, habits: [(0xF7DCC2, 0xF5ECD4), (0xD8D4F1, 0xEEEBEE), (0xCFE2BF, 0xEEF0D8)])
    static let day = LookPalette(
        top: 0xF0D8C8, bottom: 0xF8E9DC, card: 0xFEF7EE, inset: 0xF7E9DC, line: 0xDCC2AF, text: 0x35231E, muted: 0x775F55,
        accent: 0x6D4534, selected: 0x38241F, onSelected: 0xFDF2E8, peach: 0xF0B98F, ink: 0x2E1F1B, warm: 0x984A24,
        sky: 0x5FA9CF, habits: [(0xF4C29B, 0xFAE3CB), (0xF3CFCF, 0xFAEAE2), (0xCDD9EA, 0xF0EBE6)])
    static let sunset = LookPalette(
        top: 0xEFD0DD, bottom: 0xF8E6EA, card: 0xFEF4F6, inset: 0xF8E4EA, line: 0xDFB9C7, text: 0x3A1E2B, muted: 0x7C5A69,
        accent: 0xA0365F, selected: 0x43202E, onSelected: 0xFDEEF2, peach: 0xF3BD98, ink: 0x331B26, warm: 0x98432F,
        sky: 0x7A4F8F, habits: [(0xF5C6A5, 0xFBE6D4), (0xCDBFF0, 0xEBE0F3), (0xF4C6D4, 0xFBE7EC)])
    static let night = LookPalette(
        top: 0x121016, bottom: 0x16131D, card: 0x2B2833, inset: 0x1D1B26, line: 0x49465B, text: 0xF3EEEA, muted: 0xAAA4B4,
        accent: 0xA3ABF0, selected: 0xF3EEEA, onSelected: 0x1A1824, peach: 0xDBA67C, ink: 0x231B1C, warm: 0xE2AE86,
        sky: 0x1C2558, habits: [(0x7A5C4B, 0x4A3F45), (0x5D5480, 0x423D58), (0x80523F, 0x4C3B41)])

    static func of(_ time: DayTime) -> LookPalette {
        switch time {
        case .rano: return .morning
        case .den: return .day
        case .zapad: return .sunset
        case .noc: return .night
        }
    }
}

/// The current place and time of day. Views read it through `Theme`, so they repaint by themselves
/// when the time of day or the chosen place changes.
@Observable
final class Look: @unchecked Sendable {
    static let shared = Look()
    static let environmentKey = "sceneEnvironment"

    private(set) var time: DayTime
    var environment: SceneEnvironment {
        didSet { UserDefaults.standard.set(environment.rawValue, forKey: Self.environmentKey) }
    }

    private init() {
        time = DayTime.at(hour: Calendar.current.component(.hour, from: Date()))
        environment = UserDefaults.standard.string(forKey: Self.environmentKey).flatMap { SceneEnvironment(rawValue: $0) } ?? .utes
    }

    /// Called when the app opens and every minute while it is open.
    @MainActor func refresh(now: Date = Date()) {
        let current = DayTime.at(hour: Calendar.current.component(.hour, from: now))
        guard current != time else { return }
        withAnimation(.easeInOut(duration: 0.6)) { time = current }
        Self.applyControlAppearance()
    }

    /// Colours for light mode. At night the app is dark; someone who keeps it light gets the day colours.
    var lightPalette: LookPalette { time == .noc ? .day : LookPalette.of(time) }

    /// Pale skies need dark text, the others white.
    var sceneNeedsDarkText: Bool {
        switch (environment, time) {
        case (.zatoka, .rano), (.zatoka, .den), (.jezero, .rano), (.jezero, .den), (.jezirko, .rano): return true
        default: return false
        }
    }
    var sceneText: Color { sceneNeedsDarkText ? Color(hex: "#1D3040") : .white }

    static func sceneName(_ environment: SceneEnvironment, _ time: DayTime) -> String { "\(environment.rawValue)-\(time.rawValue)" }

    // MARK: UIKit controls

    /// The bundled serif; without it the system's own serif stands in.
    static func registerFonts() {
        guard let url = Bundle.main.url(forResource: "InstrumentSerif-Regular", withExtension: "ttf") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }

    static func uiSerif(_ size: CGFloat) -> UIFont {
        UIFont(name: "InstrumentSerif-Regular", size: size) ?? .systemFont(ofSize: size, weight: .semibold)
    }

    /// Segmented pickers and navigation titles, which SwiftUI can't style itself.
    @MainActor static func applyControlAppearance() {
        let light = shared.lightPalette, dark = LookPalette.night
        func color(_ key: KeyPath<LookPalette, UInt32>) -> UIColor {
            UIColor(Color.dynamic(light: light[keyPath: key], dark: dark[keyPath: key]))
        }
        let segmented = UISegmentedControl.appearance()
        segmented.selectedSegmentTintColor = color(\.selected)
        segmented.backgroundColor = color(\.card)
        segmented.setTitleTextAttributes([.foregroundColor: color(\.muted)], for: .normal)
        segmented.setTitleTextAttributes([.foregroundColor: color(\.onSelected)], for: .selected)
        let bar = UINavigationBar.appearance()
        bar.largeTitleTextAttributes = [.font: uiSerif(40)]
        bar.titleTextAttributes = [.font: uiSerif(22)]
    }
}

extension Theme {
    private static func pick(_ key: KeyPath<LookPalette, UInt32>) -> Color {
        Color.dynamic(light: Look.shared.lightPalette[keyPath: key], dark: LookPalette.night[keyPath: key])
    }

    static var backgroundTop: Color { pick(\.top) }
    static var backgroundBottom: Color { pick(\.bottom) }
    static var card: Color { pick(\.card) }
    /// A row inside a card.
    static var inset: Color { pick(\.inset) }
    static var line: Color { pick(\.line) }
    static var text: Color { pick(\.text) }
    static var muted: Color { pick(\.muted) }
    /// Buttons, links and small icons.
    static var accent: Color { pick(\.accent) }
    static var selected: Color { pick(\.selected) }
    static var onSelected: Color { pick(\.onSelected) }
    static var peach: Color { pick(\.peach) }
    /// Text on `peach`.
    static var ink: Color { pick(\.ink) }
    /// "Přesunuto · včera".
    static var warm: Color { pick(\.warm) }

    static func habitGradient(_ index: Int) -> LinearGradient {
        let light = Look.shared.lightPalette.habits[index % 3], dark = LookPalette.night.habits[index % 3]
        return LinearGradient(colors: [Color.dynamic(light: light.0, dark: dark.0), Color.dynamic(light: light.1, dark: dark.1)],
                              startPoint: UnitPoint(x: 0.35, y: 0), endPoint: UnitPoint(x: 0.65, y: 1))
    }
}

extension Font {
    /// The tall serif used for headings (Instrument Serif, bundled). Grows with Dynamic Type.
    static func serif(_ size: CGFloat, relativeTo style: Font.TextStyle = .title2) -> Font {
        .custom("InstrumentSerif-Regular", size: size, relativeTo: style)
    }
}
