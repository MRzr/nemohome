import SwiftUI
import UIKit
import NemoCore

/// Colours, spacing and type used across the app. Every colour adapts to light and dark mode.
/// Surfaces that change with the time of day are in Look.swift (the widgets share only this file).
enum Theme {
    static let corner: CGFloat = 22
    static let smallCorner: CGFloat = 16
    /// Rows in cards are as tall as a name with labels under it, so lists look even.
    static let rowHeight: CGFloat = 46
    static let padding: CGFloat = 16
    static let rowSpacing: CGFloat = 10

    /// Nemo orange: the fish.
    static let brand = Color.dynamic(light: 0xC96A38, dark: 0xE8A273)
    /// Soft sea blue: the home.
    static let sea = Color.dynamic(light: 0x2F80C0, dark: 0x5AA6E0)

    static let habit = Color.dynamic(light: 0x9B7BE0, dark: 0xB79CF5)
    static let personal = Color.dynamic(light: 0x4C9BF5, dark: 0x7AB8FF)
    static let home = Color.dynamic(light: 0x22B5A5, dark: 0x4FE0CC)
    static let overdue = Color.dynamic(light: 0xE5484D, dark: 0xFF6369)
    static let skipped = Color.dynamic(light: 0x9CA3AF, dark: 0x6B7280)
    static let postponed = Color.dynamic(light: 0xE8A23A, dark: 0xF5B54F)
    static let done = Color.dynamic(light: 0x2EA86B, dark: 0x4ADE80)

    /// Text on the coloured shopping tiles: white was too faint on most of them.
    static let onTile = Color(hex: "#20242E")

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

    /// For small text and labels in a colour of its own (yellow and orange were lost on the pale cards):
    /// the same hue, darker by day and lighter at night. Icons and dots keep the original colour.
    var readable: Color { adjusted { Contrast.readable($0, dark: $1) } }

    /// The colour as a surface with text on it. The text gets `onFilled` of the same colour.
    var filled: Color { adjusted { rgb, _ in Contrast.filled(rgb).surface } }

    /// Text on `filled`: white, or dark on light colours.
    var onFilled: Color {
        adjusted { rgb, _ in Contrast.filled(rgb).darkText ? (0x20 / 255, 0x24 / 255, 0x2E / 255) : (1, 1, 1) }
    }

    /// Dark enough for white text, where iOS always draws it white (swipe buttons).
    var underWhite: Color { adjusted { rgb, _ in Contrast.underWhite(rgb) } }

    private func adjusted(_ change: @escaping @Sendable (Contrast.RGB, _ dark: Bool) -> Contrast.RGB) -> Color {
        let base = UIColor(self)
        return Color(uiColor: UIColor { traits in
            let color = base.resolvedColor(with: traits)
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            guard color.getRed(&r, green: &g, blue: &b, alpha: &a), a > 0.99 else { return color }
            let c = change((Double(r), Double(g), Double(b)), traits.userInterfaceStyle == .dark)
            return UIColor(red: c.r, green: c.g, blue: c.b, alpha: 1)
        })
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
