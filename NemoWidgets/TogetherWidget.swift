import SwiftUI
import WidgetKit
import AppIntents
import NemoCore

/// Which day the widget counts from.
enum TogetherWidgetKind: String, AppEnum {
    case relationship, wedding

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Počítat od"
    static let caseDisplayRepresentations: [TogetherWidgetKind: DisplayRepresentation] = [
        .relationship: "Začátek vztahu",
        .wedding: "Svatba",
    ]

    var kind: TogetherDate.Kind { self == .wedding ? .wedding : .relationship }
}

struct TogetherConfigIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Dny spolu"
    static let description = IntentDescription("Počítat dny od začátku vztahu, nebo od svatby.")

    @Parameter(title: "Počítat od", default: .relationship)
    var from: TogetherWidgetKind
}

struct TogetherEntry: TimelineEntry {
    let date: Date
    let day: LocalDate
    /// Nil until a date is set in the app.
    let item: TogetherDate?
    let names: String?
}

struct TogetherProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TogetherEntry { sample(.relationship) }

    func snapshot(for configuration: TogetherConfigIntent, in context: Context) async -> TogetherEntry {
        let entry = self.entries(configuration, days: 1)[0]
        return entry.item == nil && context.isPreview ? sample(configuration.from.kind) : entry
    }

    func timeline(for configuration: TogetherConfigIntent, in context: Context) async -> Timeline<TogetherEntry> {
        // A week of midnights ahead, so the number changes on time even if iOS delays a refresh.
        var entries = self.entries(configuration, days: 7)
        entries += DayTime.changes(after: entries[0].date, days: 7).map { change in
            let day = LocalDate(date: change)
            return TogetherEntry(date: change, day: day, item: entries[0].item, names: entries[0].names)
        }
        entries.sort { $0.date < $1.date }
        let refresh: TimeInterval = entries[0].item == nil ? 3600 : 24 * 3600
        return Timeline(entries: entries, policy: .after(Date().addingTimeInterval(refresh)))
    }

    private func entries(_ configuration: TogetherConfigIntent, days: Int) -> [TogetherEntry] {
        let state = WidgetData.load()
        let dates = state?.togetherDates ?? []
        // Only one of the two dates set: show that one.
        let item = dates.first(configuration.from.kind) ?? dates.first
        let names = state?.coupleNames(deviceMemberID: NemoStorage.deviceMemberID)
        let today = LocalDate.today()
        return (0..<days).map { offset in
            let day = today.adding(days: offset)
            return TogetherEntry(date: offset == 0 ? Date() : day.startOfDay(), day: day, item: item, names: names)
        }
    }

    func sample(_ kind: TogetherDate.Kind) -> TogetherEntry {
        let today = LocalDate.today()
        return TogetherEntry(date: Date(), day: today, item: TogetherDate(kind: kind, date: today.adding(days: -1234)), names: nil)
    }
}

struct TogetherWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "NemoTogether", intent: TogetherConfigIntent.self, provider: TogetherProvider()) { entry in
            TogetherWidgetView(entry: entry)
                .widgetLook(entry.date)
        }
        .configurationDisplayName("Dny spolu")
        .description("Kolik dní jste spolu, nebo kolik dní jste manželé.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct TogetherWidgetView: View {
    @Environment(\.shownFamily) private var family
    let entry: TogetherEntry

    var body: some View {
        if let item = entry.item {
            content(item, number: CzechFormat.number(item.days(on: entry.day)),
                    label: "\(item.dayWord(on: entry.day)) \(item.kind.counted)")
        } else if family == .accessoryCircular {
            Image(systemName: "heart")
        } else {
            Text("❤️ Zadej datum v NEMO: Další › Dny spolu").font(.caption)
        }
    }

    @ViewBuilder private func content(_ item: TogetherDate, number: String, label: String) -> some View {
        switch family {
        case .accessoryInline:
            Text("\(item.kind.emoji) \(number) \(label)")
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: "heart.fill").font(.caption2)
                    Text(number).font(.headline.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
                    Text(item.dayWord(on: entry.day)).font(.caption2)
                }
                .padding(4)
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Label("\(number) \(item.dayWord(on: entry.day))", systemImage: "heart.fill")
                    .font(.headline).widgetAccentable()
                Text(item.kind.counted).font(.caption)
                Text(item.elapsedText(on: entry.day)).font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            HStack(spacing: 16) {
                count(item, number: number, label: label)
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.elapsedText(on: entry.day)).font(.subheadline.weight(.semibold))
                    let next = item.nextAnniversary(after: entry.day)
                    Text("\(Czech.count(next.years, "rok", "roky", "let")) \(Occasion.when(daysLeft: entry.day.days(until: next.date)).lowercased())")
                        .font(.caption).foregroundStyle(WidgetCaption())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        default:
            count(item, number: number, label: label)
        }
    }

    private func count(_ item: TogetherDate, number: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(item.kind.emoji).font(.title2)
            Text(number)
                .font(.widgetSerif(54))
                .lineLimit(1).minimumScaleFactor(0.5)
                .widgetAccentable()
            Text(label).font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
            if let names = entry.names {
                Text(names).font(.caption2).foregroundStyle(WidgetCaption()).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
