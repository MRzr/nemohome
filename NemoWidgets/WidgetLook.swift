import SwiftUI
import WidgetKit

/// The app's colours on the widgets, by the time of day of the timeline entry.
struct WidgetLook {
    let time: DayTime
    private var palette: LookPalette { LookPalette.of(time) }

    init(_ date: Date) { time = DayTime.at(date) }

    var top: Color { Self.color(palette.top) }
    var bottom: Color { Self.color(palette.bottom) }
    var text: Color { Self.color(palette.text) }
    var muted: Color { Self.color(palette.muted) }
    var scheme: ColorScheme { time == .noc ? .dark : .light }

    private static func color(_ value: UInt32) -> Color {
        Color(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}

extension View {
    /// Colours and background of a widget on the home screen. On the lock screen iOS colours it itself.
    func widgetLook(_ date: Date) -> some View { modifier(WidgetLookModifier(look: WidgetLook(date))) }

    /// Only the colours of the texts; the tests that draw the widgets use it too.
    func widgetColors(_ look: WidgetLook) -> some View {
        foregroundStyle(look.text)
            .environment(\.captionColor, look.muted)
            .environment(\.colorScheme, look.scheme)
    }
}

private struct WidgetLookModifier: ViewModifier {
    @Environment(\.shownFamily) private var family
    let look: WidgetLook

    private var onLockScreen: Bool {
        switch family {
        case .accessoryInline, .accessoryCircular, .accessoryRectangular: return true
        default: return false
        }
    }

    func body(content: Content) -> some View {
        if onLockScreen {
            content.containerBackground(.fill.tertiary, for: .widget)
        } else {
            content
                .widgetColors(look)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [look.top, look.bottom], startPoint: .top, endPoint: .bottom)
                }
        }
    }
}

/// Quieter text in the widgets. Not `.secondary`: that is the text at half strength, too pale by day.
/// On the lock screen, which iOS colours itself, it stays the system's secondary style.
struct WidgetCaption: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> AnyShapeStyle {
        environment.captionColor.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.secondary)
    }
}

private struct CaptionColorKey: EnvironmentKey {
    static var defaultValue: Color? { nil }
}

extension EnvironmentValues {
    fileprivate var captionColor: Color? {
        get { self[CaptionColorKey.self] }
        set { self[CaptionColorKey.self] = newValue }
    }
}

extension Font {
    /// The app's heading font (Instrument Serif, listed in the widgets' Info.plist).
    static func widgetSerif(_ size: CGFloat) -> Font { .custom("InstrumentSerif-Regular", size: size) }
}

/// WidgetKit's `widgetFamily` is read-only, so the tests that draw the widgets set the size through `pictureFamily`.
private struct PictureFamilyKey: EnvironmentKey {
    static var defaultValue: WidgetFamily? { nil }
}

extension EnvironmentValues {
    /// Set only when a widget is drawn outside WidgetKit.
    var pictureFamily: WidgetFamily? {
        get { self[PictureFamilyKey.self] }
        set { self[PictureFamilyKey.self] = newValue }
    }

    /// The size the widget is drawn in.
    var shownFamily: WidgetFamily { pictureFamily ?? widgetFamily }
}
