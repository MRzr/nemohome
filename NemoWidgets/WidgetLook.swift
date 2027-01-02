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
}

private struct WidgetLookModifier: ViewModifier {
    @Environment(\.widgetFamily) private var family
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
                .foregroundStyle(look.text, look.muted)
                .environment(\.colorScheme, look.scheme)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [look.top, look.bottom], startPoint: .top, endPoint: .bottom)
                }
        }
    }
}

extension Font {
    /// The app's heading font (Instrument Serif, listed in the widgets' Info.plist).
    static func widgetSerif(_ size: CGFloat) -> Font { .custom("InstrumentSerif-Regular", size: size) }
}
