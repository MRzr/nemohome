import SwiftUI
import NemoCore

// Shared with the widgets, so they change colours with the app.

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

    /// By the real sunrise and sunset of that day (worked out from the date, no location needed),
    /// or always 5–10–18–21 when that is switched off in Nastavení › Prostředí.
    static func at(_ date: Date) -> DayTime {
        switch Daylight.phase(at: date, bySun: followsSun) {
        case .morning: return .rano
        case .day: return .den
        case .sunset: return .zapad
        case .night: return .noc
        }
    }

    static let sunKey = "dayTimeBySun"
    /// Shared with the widgets.
    static var followsSun: Bool { UserDefaults.shared.object(forKey: sunKey) as? Bool ?? true }

    /// "7:28", when this time of day begins on `date`.
    static func begins(_ time: DayTime, on date: Date) -> TimeOfDay {
        let starts = Daylight.boundaries(on: date, bySun: followsSun)
        let minutes = starts[allCases.firstIndex(of: time) ?? 0]
        return TimeOfDay(minutes / 60, minutes % 60)
    }

    /// The next changes of colour after `date`, for the widgets' timelines.
    static func changes(after date: Date, days: Int = 2) -> [Date] {
        let today = LocalDate(date: date)
        return (0..<days).flatMap { offset -> [Date] in
            let day = today.adding(days: offset)
            return allCases.map { time in
                let start = begins(time, on: day.at(hour: 12, minute: 0))
                return day.at(hour: start.hour, minute: start.minute)
            }
        }
        .filter { $0 > date }
    }
}

/// Surface colours for one time of day.
struct LookPalette {
    let top, bottom, card, inset, line, text, muted, accent, selected, onSelected, peach, ink, warm, sky: UInt32

    static let morning = LookPalette(
        top: 0xCFE2C5, bottom: 0xE6EEDA, card: 0xFBF8EC, inset: 0xEEF0DC, line: 0xB9C8A8, text: 0x22332A, muted: 0x516256,
        accent: 0x3A6A48, selected: 0x1F3527, onSelected: 0xF6F8EA, peach: 0xF2C9A4, ink: 0x22302A, warm: 0x8F4F26,
        sky: 0xBFD9DC)
    static let day = LookPalette(
        top: 0xF0D8C8, bottom: 0xF8E9DC, card: 0xFEF7EE, inset: 0xF7E9DC, line: 0xDCC2AF, text: 0x35231E, muted: 0x705A50,
        accent: 0x6D4534, selected: 0x38241F, onSelected: 0xFDF2E8, peach: 0xF0B98F, ink: 0x2E1F1B, warm: 0x984A24,
        sky: 0x5FA9CF)
    static let sunset = LookPalette(
        top: 0xEFD0DD, bottom: 0xF8E6EA, card: 0xFEF4F6, inset: 0xF8E4EA, line: 0xDFB9C7, text: 0x3A1E2B, muted: 0x725361,
        accent: 0xA0365F, selected: 0x43202E, onSelected: 0xFDEEF2, peach: 0xF3BD98, ink: 0x331B26, warm: 0x98432F,
        sky: 0x7A4F8F)
    static let night = LookPalette(
        top: 0x121016, bottom: 0x16131D, card: 0x2B2833, inset: 0x1D1B26, line: 0x49465B, text: 0xF3EEEA, muted: 0xAAA4B4,
        accent: 0xA3ABF0, selected: 0xF3EEEA, onSelected: 0x1A1824, peach: 0xDBA67C, ink: 0x231B1C, warm: 0xE2AE86,
        sky: 0x1C2558)

    static func of(_ time: DayTime) -> LookPalette {
        switch time {
        case .rano: return .morning
        case .den: return .day
        case .zapad: return .sunset
        case .noc: return .night
        }
    }
}
