import SwiftUI
import UIKit
import CoreText

/// Where Nemo lives. Picked in Nastavení › Vzhled; every place has its own four times of day.
enum SceneEnvironment: String, CaseIterable, Identifiable {
    case zatoka, utes, jezirko, jezero, fudzi, perly, lotos
    var id: String { rawValue }

    var title: String {
        switch self {
        case .zatoka: return "Zátoka"
        case .utes: return "Útes"
        case .jezirko: return "Jezírko"
        case .jezero: return "Horské jezero"
        case .fudzi: return "Sakury pod Fudži"
        case .perly: return "Perlové moře"
        case .lotos: return "Lotosová laguna"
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
        time = DayTime.at(Date())
        environment = UserDefaults.standard.string(forKey: Self.environmentKey).flatMap { SceneEnvironment(rawValue: $0) } ?? .utes
    }

    /// Called when the app opens and every minute while it is open.
    @MainActor func refresh(now: Date = Date()) {
        let current = DayTime.at(now)
        guard current != time else { return }
        withAnimation(.easeInOut(duration: 0.6)) { time = current }
        Self.applyControlAppearance()
    }

    /// Colours for light mode. At night the app is dark; someone who keeps it light gets the day colours.
    var lightPalette: LookPalette { time == .noc ? .day : LookPalette.of(time) }

    /// Pale skies need dark text, the others white.
    var sceneNeedsDarkText: Bool {
        switch (environment, time) {
        case (.zatoka, .rano), (.zatoka, .den), (.jezero, .rano), (.jezero, .den), (.jezirko, .rano),
             (.fudzi, .rano), (.fudzi, .den): return true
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
    /// Captions and other quieter text. Use this, not `.secondary`: the system's grey is too pale on the coloured pages.
    static var muted: Color { pick(\.muted) }
    /// What an empty text field says.
    static func hint(_ text: String) -> Text { Text(text).foregroundStyle(muted) }
    /// Buttons, links and small icons.
    static var accent: Color { pick(\.accent) }
    static var selected: Color { pick(\.selected) }
    static var onSelected: Color { pick(\.onSelected) }
    static var peach: Color { pick(\.peach) }
    /// Text on `peach`.
    static var ink: Color { pick(\.ink) }
    /// "Přesunuto · včera".
    static var warm: Color { pick(\.warm) }
}

extension Font {
    /// The tall serif used for headings (Instrument Serif, bundled). Grows with Dynamic Type.
    static func serif(_ size: CGFloat, relativeTo style: Font.TextStyle = .title2) -> Font {
        .custom("InstrumentSerif-Regular", size: size, relativeTo: style)
    }
}
