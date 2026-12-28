import SwiftUI
import UIKit
import NemoCore

/// Colours, spacing and type used across the app. Every colour adapts to light and dark mode.
enum Theme {
    static let corner: CGFloat = 22
    static let smallCorner: CGFloat = 14
    static let padding: CGFloat = 16
    static let rowSpacing: CGFloat = 10

    /// Nemo orange: the fish.
    static let brand = Color.dynamic(light: 0xF28C38, dark: 0xFFA455)
    /// Soft sea blue: the home.
    static let sea = Color.dynamic(light: 0x2F80C0, dark: 0x5AA6E0)

    static let habit = Color.dynamic(light: 0x9B7BE0, dark: 0xB79CF5)
    static let personal = Color.dynamic(light: 0x4C9BF5, dark: 0x7AB8FF)
    static let home = Color.dynamic(light: 0x22B5A5, dark: 0x4FE0CC)
    static let overdue = Color.dynamic(light: 0xE5484D, dark: 0xFF6369)
    static let skipped = Color.dynamic(light: 0x9CA3AF, dark: 0x6B7280)
    static let postponed = Color.dynamic(light: 0xE8A23A, dark: 0xF5B54F)
    static let done = Color.dynamic(light: 0x2EA86B, dark: 0x4ADE80)

    /// Soft sea-foam background with white cards: the app's cosy look.
    static let background = Color.dynamic(light: 0xF2F7FB, dark: 0x0D1418)
    static let card = Color.dynamic(light: 0xFFFFFF, dark: 0x1A2329)
    /// Gentle gradient behind the Today greeting.
    static let greeting = LinearGradient(
        colors: [Color.dynamic(light: 0xFFE3C7, dark: 0x4A3220), Color.dynamic(light: 0xD7ECFB, dark: 0x1B3446)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let subtle = Color(uiColor: .tertiarySystemFill)

    static func color(for kind: TaskItem.Kind) -> Color {
        kind == .home ? home : personal
    }

    static func color(for priority: Priority) -> Color {
        switch priority {
        case .high: return overdue
        case .medium: return postponed
        case .low: return personal
        case .none: return .secondary
        }
    }
}

extension Color {
    /// Hex like "#F28C38".
    init(hex: String) {
        var value: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&value)
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let v = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((v >> 16) & 0xFF) / 255,
                           green: CGFloat((v >> 8) & 0xFF) / 255,
                           blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        })
    }
}

/// Czech date formatting helpers.
enum CzechFormat {
    static let locale = Locale(identifier: "cs_CZ")

    static func weekdayAndDate(_ day: LocalDate) -> String {
        day.startOfDay().formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale)).capitalizedFirst
    }

    static func shortDate(_ day: LocalDate) -> String {
        day.startOfDay().formatted(.dateTime.day().month(.abbreviated).locale(locale))
    }

    static func monthYear(_ day: LocalDate) -> String {
        day.startOfDay().formatted(.dateTime.month(.wide).year().locale(locale)).capitalizedFirst
    }

    /// "Dnes", "Zítra", "Včera", "Před 3 dny", "Za 5 dní" or a date.
    static func relative(_ day: LocalDate, today: LocalDate) -> String {
        let diff = today.days(until: day)
        switch diff {
        case 0: return "Dnes"
        case 1: return "Zítra"
        case -1: return "Včera"
        case 2...6: return "Za " + Czech.count(diff, "den", "dny", "dní")
        case -6 ... -2: return "Před \(-diff) dny"
        default: return shortDate(day)
        }
    }

    static func ago(_ day: LocalDate, today: LocalDate) -> String {
        let diff = day.days(until: today)
        switch diff {
        case 0: return "dnes"
        case 1: return "včera"
        default: return "před \(diff) " + Czech.plural(diff, "dnem", "dny", "dny")
        }
    }

    /// "3 245"
    static func number(_ value: Int) -> String { value.formatted(.number.locale(locale)) }

    static func percent(_ value: Double?) -> String {
        guard let value else { return "–" }
        return "\(Int((value * 100).rounded())) %"
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

extension UserDefaults {
    /// Settings the widgets read too (for example the order of categories on Today).
    static let shared = UserDefaults(suiteName: NemoStorage.appGroup) ?? .standard
}
