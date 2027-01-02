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

    private static func mix(_ a: RGB, _ b: RGB, _ k: Double) -> RGB {
        (a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k)
    }

    private static func luminance(_ c: RGB) -> Double {
        func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }
}
