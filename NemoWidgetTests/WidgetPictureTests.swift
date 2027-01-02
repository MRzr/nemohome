import XCTest
import SwiftUI
import WidgetKit
import CoreText
import NemoCore

/// Draws the widgets by day and at night into pictures attached to the test results (adding them to the
/// simulator's home screen by hand is unreliable). The widget's own sources are part of this target.
@MainActor
final class WidgetPictureTests: XCTestCase {
    private let sizes: [(family: WidgetFamily, name: String, size: CGSize)] = [
        (.systemSmall, "maly", CGSize(width: 170, height: 170)),
        (.systemMedium, "stredni", CGSize(width: 364, height: 170)),
        (.systemLarge, "velky", CGSize(width: 364, height: 382)),
    ]

    override class func setUp() {
        super.setUp()
        if let font = Bundle(for: WidgetPictureTests.self).url(forResource: "InstrumentSerif-Regular", withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(font as CFURL, .process, nil)
        }
    }

    func testFontIsBundled() {
        XCTAssertNotNil(UIFont(name: "InstrumentSerif-Regular", size: 20))
    }

    func testAgenda() {
        let provider = AgendaProvider()
        for (time, date) in times {
            var entry = provider.entry(for: AgendaConfigIntent(), state: provider.sampleState())
            entry.date = date
            for s in sizes { draw(AgendaWidgetView(entry: entry), "prehled-\(s.name)-\(time)", s.family, s.size, date) }
        }
    }

    func testShopping() {
        for (time, date) in times {
            for mode in [ShoppingWidgetMode.list, .counts] {
                let entry = ShoppingProvider().sample(mode)
                for s in sizes { draw(ShoppingWidgetView(entry: entry), "nakup-\(mode.rawValue)-\(s.name)-\(time)", s.family, s.size, date) }
            }
        }
    }

    func testTogether() {
        for (time, date) in times {
            let entry = TogetherProvider().sample(.relationship)
            for s in sizes.prefix(2) { draw(TogetherWidgetView(entry: entry), "spolu-\(s.name)-\(time)", s.family, s.size, date) }
        }
    }

    private var times: [(String, Date)] {
        let day = LocalDate(2027, 1, 2)
        return [("den", day.at(hour: 12, minute: 0)), ("noc", day.at(hour: 23, minute: 0))]
    }

    private func draw(_ view: some View, _ name: String, _ family: WidgetFamily, _ size: CGSize, _ date: Date) {
        let look = WidgetLook(date)
        // `containerBackground` draws nothing outside a real widget, so the background is put here.
        let picture = view
            .foregroundStyle(look.text, look.muted)
            .padding(16)
            .frame(width: size.width, height: size.height)
            .background(LinearGradient(colors: [look.top, look.bottom], startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .environment(\.pictureFamily, family)
            .environment(\.colorScheme, look.scheme)
            .environment(\.locale, Locale(identifier: "cs_CZ"))
        let renderer = ImageRenderer(content: picture)
        renderer.scale = 3
        guard let image = renderer.uiImage else { return XCTFail("Nothing drawn: \(name)") }
        let attachment = XCTAttachment(image: image)
        attachment.name = name
        attachment.lifetime = XCTAttachment.Lifetime.keepAlways
        add(attachment)
    }
}
