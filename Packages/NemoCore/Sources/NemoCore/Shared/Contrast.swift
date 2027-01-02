import Foundation

/// Keeps coloured small text readable: the same hue, only darker on light cards and lighter on dark ones.
public enum Contrast {
    public typealias RGB = (r: Double, g: Double, b: Double)

    /// What WCAG asks of small text.
    public static let smallText = 4.5
    /// The darkest light card rows and the lightest dark ones the app has (see `LookPalette`).
    public static let lightSurface: RGB = (0xEE / 255, 0xE2 / 255, 0xD8 / 255)
    public static let darkSurface: RGB = (0x30 / 255, 0x2D / 255, 0x39 / 255)
    /// Labels lie on a pale tint of their own colour.
    public static let tint = 0.14

    public static func ratio(_ a: RGB, _ b: RGB) -> Double {
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    /// `color`, changed only as much as it needs to be read on a card tinted with itself.
    public static func readable(_ color: RGB, dark: Bool) -> RGB {
        let background = mix(dark ? darkSurface : lightSurface, color, tint)
        let end: RGB = dark ? (1, 1, 1) : (0, 0, 0)
        for step in 0...50 {
            let candidate = mix(color, end, Double(step) / 50)
            if ratio(candidate, background) >= smallText { return candidate }
        }
        return end
    }

    /// A coloured surface with text on it: the surface and whether its text is dark.
    /// Middling and dark colours get a little darker under white text; yellow, orange and other light ones
    /// stay as they are and carry dark text.
    public static func filled(_ color: RGB) -> (surface: RGB, darkText: Bool) {
        if ratio(color, (1, 1, 1)) < 2.9 { return (color, true) }
        return (underWhite(color, atLeast: 5.4), false)
    }

    /// `color`, darkened only as much as white text on it needs (swipe buttons, whose text is always white).
    public static func underWhite(_ color: RGB, atLeast wanted: Double = smallText) -> RGB {
        for step in 0...50 {
            let candidate = mix(color, (0, 0, 0), Double(step) / 50)
            if ratio(candidate, (1, 1, 1)) >= wanted { return candidate }
        }
        return (0, 0, 0)
    }

    private static func mix(_ a: RGB, _ b: RGB, _ k: Double) -> RGB {
        (a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k)
    }

    private static func luminance(_ c: RGB) -> Double {
        func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }
}
