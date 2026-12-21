import SwiftUI
import WidgetKit
import NemoCore

/// "Nákup v obchodě": the shopping list on the lock screen, but only while you're in a shop
/// (a branch chosen at a loyalty card). Elsewhere the widget stays empty.
struct ShopEntry: TimelineEntry {
    let date: Date
    /// nil = not at a shop: nothing is shown.
    let shop: String?
    let items: [ShoppingItem]
}

struct ShopProvider: TimelineProvider {
    func placeholder(in context: Context) -> ShopEntry { sample }

    func getSnapshot(in context: Context, completion: @escaping (ShopEntry) -> Void) {
        // The widget gallery shows what it looks like in a shop.
        if context.isPreview { return completion(sample) }
        completion(timeline(now: Date()).first ?? sample)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ShopEntry>) -> Void) {
        // The app reloads the widget when you walk in or out and when the list changes;
        // the last entry hides the list if the "walked out" event never comes.
        completion(Timeline(entries: timeline(now: Date()), policy: .never))
    }

    private func timeline(now: Date) -> [ShopEntry] {
        let items = ShoppingList.aisles(WidgetData.load()?.shopping ?? []).flatMap(\.items)
        return ShopPresence.timeline(ShopPresence.current, now: now).map {
            ShopEntry(date: $0.date, shop: $0.shop?.shopName, items: items)
        }
    }

    private var sample: ShopEntry {
        var items: [ShoppingItem] = []
        for name in ["Rohlíky", "Mléko", "Banány", "Rajčata", "Sýr"] { ShoppingList.add(name, to: &items, by: nil) }
        return ShopEntry(date: Date(), shop: "Albert", items: items)
    }
}

struct ShopWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NemoShoppingAtShop", provider: ShopProvider()) { entry in
            ShopWidgetView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Nákup v obchodě")
        .description("Nákupní seznam na zamčené obrazovce, jen když jsi v obchodě.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}

struct ShopWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ShopEntry

    var body: some View {
        if let shop = entry.shop {
            switch family {
            case .accessoryInline:
                Text(entry.items.isEmpty ? "🛒 \(shop): nic nechybí"
                     : "🛒 \(entry.items.count): " + entry.items.map(\.name).joined(separator: ", "))
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: 0) {
                        Image(systemName: "cart.fill").font(.caption)
                        Text("\(entry.items.count)").font(.title3.bold().monospacedDigit())
                    }
                }
            default:
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Image(systemName: "cart.fill")
                        Text(shop).lineLimit(1)
                        Spacer(minLength: 2)
                        Text("\(entry.items.count)").monospacedDigit()
                    }
                    .font(.headline)
                    .widgetAccentable()
                    if entry.items.isEmpty {
                        Text("Nic nechybí 🎉").font(.caption)
                    } else {
                        Text(entry.items.map(\.name).joined(separator: ", "))
                            .font(.caption)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            // Not in a shop: an empty spot on the lock screen.
            Color.clear
        }
    }
}
