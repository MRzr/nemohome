import SwiftUI
import WidgetKit
import AppIntents
import NemoCore

/// What the shopping widget shows.
enum ShoppingWidgetMode: String, AppEnum {
    case list, counts

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Zobrazení"
    static let caseDisplayRepresentations: [ShoppingWidgetMode: DisplayRepresentation] = [
        .list: "Seznam k odškrtávání",
        .counts: "Počty podle kategorií",
    ]
}

struct ShoppingConfigIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Nákupní seznam"
    static let description = IntentDescription("Seznam k odškrtávání, nebo kolik věcí je v každé kategorii.")

    @Parameter(title: "Zobrazení", default: .list)
    var mode: ShoppingWidgetMode
}

struct ShoppingEntry: TimelineEntry {
    let date: Date
    let aisles: [(category: GroceryCategory, items: [ShoppingItem])]
    let mode: ShoppingWidgetMode
    var total: Int { aisles.reduce(0) { $0 + $1.items.count } }
}

struct ShoppingProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ShoppingEntry { sample(.list) }

    func snapshot(for configuration: ShoppingConfigIntent, in context: Context) async -> ShoppingEntry {
        if let state = WidgetData.load(), !state.shopping.isEmpty || !context.isPreview {
            return ShoppingEntry(date: Date(), aisles: ShoppingList.aisles(state.shopping), mode: configuration.mode)
        }
        return sample(configuration.mode)
    }

    func timeline(for configuration: ShoppingConfigIntent, in context: Context) async -> Timeline<ShoppingEntry> {
        let items = WidgetData.load()?.shopping ?? []
        // The app reloads the widget on every change; this is only a fallback.
        let now = Date(), aisles = ShoppingList.aisles(items), end = now.addingTimeInterval(3600)
        let dates = [now] + DayTime.changes(after: now).filter { $0 < end }
        return Timeline(entries: dates.map { ShoppingEntry(date: $0, aisles: aisles, mode: configuration.mode) },
                        policy: .after(end))
    }

    func sample(_ mode: ShoppingWidgetMode) -> ShoppingEntry {
        var items: [ShoppingItem] = []
        for name in ["Rohlíky", "Mléko", "Banány", "Rajčata", "Sýr", "Káva"] {
            ShoppingList.add(name, to: &items, by: nil)
        }
        return ShoppingEntry(date: Date(), aisles: ShoppingList.aisles(items), mode: mode)
    }
}

struct ShoppingWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "NemoShopping", intent: ShoppingConfigIntent.self, provider: ShoppingProvider()) { entry in
            ShoppingWidgetView(entry: entry)
                .widgetLook(entry.date)
        }
        .configurationDisplayName("Nákupní seznam")
        .description("Odškrtávej nakoupené přímo z plochy, nebo sleduj, kolik čeho je potřeba.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge, .accessoryRectangular])
    }
}

struct ShoppingWidgetView: View {
    @Environment(\.shownFamily) private var family
    let entry: ShoppingEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                let small = family == .accessoryRectangular
                Text(small ? "🛒 Nákup" : "Nákup").font(small ? .caption.bold() : .widgetSerif(22))
                Spacer()
                Text("\(entry.total)").font(small ? .caption.bold() : .widgetSerif(22)).foregroundStyle(WidgetCaption())
            }
            if entry.total == 0 {
                Spacer()
                Text("Nic nechybí 🎉").font(.caption).foregroundStyle(WidgetCaption())
                Spacer()
            } else if entry.mode == .counts || family == .accessoryRectangular {
                counts
            } else {
                list
            }
        }
    }

    private var maxRows: Int {
        switch family {
        case .systemSmall: 4
        case .systemMedium: 4
        case .systemLarge, .systemExtraLarge: 11
        default: 3
        }
    }

    /// Tap a row to mark it bought (works without opening the app).
    @ViewBuilder private var list: some View {
        let flat = entry.aisles.flatMap(\.items)
        let columns = family == .systemExtraLarge ? 3 : family == .systemMedium ? 2 : 1
        // Leave a row for "a dalších…" when not everything fits.
        let rows = flat.count > maxRows * columns ? maxRows - 1 : maxRows
        let shown = Array(flat.prefix(rows * columns))
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .leading), count: columns),
                  alignment: .leading, spacing: 5) {
            ForEach(shown) { item in
                Button(intent: ToggleItemIntent(itemID: "s-\(item.id.uuidString)")) {
                    HStack(spacing: 6) {
                        Image(systemName: "circle").font(.caption).foregroundStyle(Color(hex: item.category.colorHex))
                        Text(item.emoji).font(.caption)
                        Text(item.name).font(.caption).lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        if flat.count > shown.count {
            Text("a dalších \(flat.count - shown.count)…").font(.caption2).foregroundStyle(WidgetCaption())
        }
        Spacer(minLength: 0)
    }

    @ViewBuilder private var counts: some View {
        let columns = family == .systemSmall || family == .accessoryRectangular ? 1 : family == .systemExtraLarge ? 3 : 2
        let shown = Array(entry.aisles.prefix(family == .systemLarge || family == .systemExtraLarge ? 12 * columns / 2 : (columns == 1 ? 4 : 8)))
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .leading), count: columns),
                  alignment: .leading, spacing: 5) {
            ForEach(shown, id: \.category) { aisle in
                HStack(spacing: 6) {
                    Text(aisle.category.emoji).font(.caption)
                    Text(aisle.category.czech).font(.caption).lineLimit(1).minimumScaleFactor(0.75)
                    Spacer(minLength: 2)
                    Text("\(aisle.items.count)")
                        .font(.caption.bold().monospacedDigit())
                        .padding(.horizontal, 6)
                        .background(Color(hex: aisle.category.colorHex).opacity(0.3), in: Capsule())
                }
            }
        }
        Spacer(minLength: 0)
    }
}
