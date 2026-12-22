import SwiftUI
import WidgetKit
import AppIntents
import NemoCore

struct AgendaEntry: TimelineEntry {
    let date: Date
    let day: LocalDate
    let items: [AgendaItem]
    /// Open items per kind, for the header and the small sizes.
    let open: [AgendaItem.Kind: Int]
    let personName: String?
    let configuration: AgendaConfigIntent
    /// Set when the widget can't read the app's data; shown instead of the list.
    var problem: String? = nil

    var openTotal: Int { open.values.reduce(0, +) }
}

struct AgendaProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> AgendaEntry {
        entry(for: AgendaConfigIntent(), state: sampleState())
    }

    func snapshot(for configuration: AgendaConfigIntent, in context: Context) async -> AgendaEntry {
        if let state = WidgetData.load() { return entry(for: configuration, state: state) }
        // The widget gallery may show the sample; a placed widget never does.
        return context.isPreview ? entry(for: configuration, state: sampleState()) : problemEntry(configuration)
    }

    func timeline(for configuration: AgendaConfigIntent, in context: Context) async -> Timeline<AgendaEntry> {
        let now: AgendaEntry
        if let state = WidgetData.load() {
            now = entry(for: configuration, state: state)
        } else {
            now = problemEntry(configuration)
        }
        // Refresh after midnight so the widget moves to the new day; the app reloads it on every change.
        let midnight = LocalDate.today().adding(days: 1).startOfDay().addingTimeInterval(60)
        return Timeline(entries: [now], policy: .after(midnight))
    }

    private func problemEntry(_ configuration: AgendaConfigIntent) -> AgendaEntry {
        let text = NemoStorage.isSharedContainerAvailable
            ? "Otevři jednou aplikaci NEMO home, pak se tu objeví tvoje úkoly."
            : "Widget nevidí data aplikace. V Xcode zapni App Group group.cz.nemohome.app u aplikace i widgetu."
        return AgendaEntry(date: Date(), day: .today(), items: [], open: [:], personName: nil,
                           configuration: configuration, problem: text)
    }

    private func sampleState() -> NemoState {
        let sample = SampleData.make(today: .today())
        return NemoState(planner: sample.planner, household: sample.household, members: sample.members,
                         rooms: sample.rooms, categories: sample.categories, notificationSettings: NotificationSettings())
    }

    private func entry(for configuration: AgendaConfigIntent, state: NemoState) -> AgendaEntry {
        let today = LocalDate.today()
        let order = (UserDefaults(suiteName: NemoStorage.appGroup)?.string(forKey: "todayOrder") ?? "habits,home,personal")
            .split(separator: ",")
            .compactMap { name -> AgendaItem.Kind? in
                switch name {
                case "habits": return .habit
                case "home": return .home
                case "personal": return .personal
                default: return nil
                }
            }
        let all = Agenda.items(planner: state.planner, day: today, today: today,
                               member: configuration.person?.id, currentUser: state.currentMember?.id, rooms: state.rooms,
                               kinds: configuration.content.kinds)
        var open: [AgendaItem.Kind: Int] = [:]
        for item in all where !item.isDone { open[item.kind, default: 0] += 1 }
        let shown = configuration.showDone ? all : all.filter { !$0.isDone }
        let sorted = Agenda.sorted(shown, by: configuration.sort.agendaSort,
                                   categoryOrder: order.isEmpty ? [.habit, .home, .personal] : order)
        return AgendaEntry(date: Date(), day: today, items: sorted, open: open,
                           personName: configuration.person?.name, configuration: configuration)
    }
}

struct AgendaWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "NemoAgenda", intent: AgendaConfigIntent.self, provider: AgendaProvider()) { entry in
            AgendaWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Dnešní přehled")
        .description("Návyky, úkoly doma a připomínky na dnešek. Můžeš vybrat obsah, řazení i osobu.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge,
                            .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

@main
struct NemoWidgetsBundle: WidgetBundle {
    var body: some Widget {
        AgendaWidget()
        ShoppingWidget()
        ShopWidget()
    }
}

// MARK: - Views

struct AgendaWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AgendaEntry

    var body: some View {
        if let problem = entry.problem {
            VStack(alignment: .leading, spacing: 4) {
                Text("🐠 NEMO home").font(.caption.bold())
                Text(problem).font(.caption2).minimumScaleFactor(0.7)
            }
        } else {
            content
        }
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryInline:
            Text(entry.openTotal == 0 ? "Vše hotovo" : "Zbývá \(entry.openTotal)")
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Text("\(entry.openTotal)").font(.title2.bold())
                    Text("zbývá").font(.caption2)
                }
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.openTotal == 0 ? "Vše hotovo 🎉" : "Dnes zbývá \(entry.openTotal)")
                    .font(.headline)
                ForEach(entry.items.filter { !$0.isDone }.prefix(2)) { item in
                    Text("• " + item.title).font(.caption).lineLimit(1)
                }
            }
        case .systemSmall:
            smallView
        default:
            listView(limit: family == .systemMedium ? 4 : family == .systemLarge ? 10 : 14)
        }
    }

    private var title: String {
        var text = CzechFormat.weekdayAndDate(entry.day)
        if let name = entry.personName { text += " · \(name)" }
        return text
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(CzechFormat.shortDate(entry.day)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            if entry.openTotal == 0 {
                Spacer()
                Text("Vše hotovo 🎉").font(.headline)
                Spacer()
            } else {
                Text("Dnes tě čeká").font(.caption).foregroundStyle(.secondary)
                countLine(.habit, Czech.count(entry.open[.habit] ?? 0, "návyk", "návyky", "návyků"))
                countLine(.home, Czech.count(entry.open[.home] ?? 0, "úkol doma", "úkoly doma", "úkolů doma"))
                countLine(.personal, Czech.count(entry.open[.personal] ?? 0, "připomínka", "připomínky", "připomínek"))
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func countLine(_ kind: AgendaItem.Kind, _ text: String) -> some View {
        if (entry.open[kind] ?? 0) > 0 {
            HStack(spacing: 5) {
                // Her pick: Apple emoji 🌿 for habits and 🏡 for home; reminders keep the checklist symbol.
                Group {
                    if let emoji = emoji(kind) {
                        Text(emoji).font(.caption)
                    } else {
                        Image(systemName: symbol(kind))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(color(kind))
                    }
                }
                .frame(width: 16)
                Text(text).font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
    }

    /// Rows that fit: each row counts 1, a gap between categories counts a third of a row.
    private func fitting(_ items: [AgendaItem], rows: Double) -> [AgendaItem] {
        var used = 0.0
        var result: [AgendaItem] = []
        for item in items {
            let gap = (result.last.map { $0.kind != item.kind } ?? false) ? 0.34 : 0
            guard used + 1 + gap <= rows + 0.01 else { break }
            used += 1 + gap
            result.append(item)
        }
        return result
    }

    private func column(_ items: [AgendaItem]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                // A little gap where a new category starts (návyky, domov, připomínky).
                itemRow(item)
                    .padding(.top, index > 0 && items[index - 1].kind != item.kind ? 6 : 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func listView(limit: Int) -> some View {
        let columns = family == .systemExtraLarge ? 2 : 1
        // Rows that fit under the header in one column (leaving room for "a další…").
        let rows: Double = family == .systemMedium ? 3.4 : family == .systemLarge ? 8.6 : 8.6
        var columnItems: [[AgendaItem]] = []
        var rest = entry.items[...]
        for _ in 0..<columns {
            let part = fitting(Array(rest), rows: rows)
            columnItems.append(part)
            rest = rest.dropFirst(part.count)
        }
        let shownCount = columnItems.reduce(0) { $0 + $1.count }
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title).font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer()
                Text(entry.openTotal == 0 ? "hotovo" : "zbývá \(entry.openTotal)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if entry.items.isEmpty {
                Spacer()
                Text(entry.openTotal == 0 ? "Vše hotovo 🎉" : "Nic tu není")
                    .font(.headline).frame(maxWidth: .infinity)
                Spacer()
            } else {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(Array(columnItems.enumerated()), id: \.offset) { _, items in column(items) }
                }
                if entry.items.count > shownCount {
                    Text("a další \(entry.items.count - shownCount)…").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func itemRow(_ item: AgendaItem) -> some View {
        HStack(spacing: 8) {
            Button(intent: ToggleItemIntent(itemID: item.id)) {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.body)
                    .foregroundStyle(item.isDone ? Theme.done : color(item.kind))
            }
            .buttonStyle(.plain)
            if let icon = item.icon {
                if icon.hasPrefix("sf:") {
                    Image(systemName: String(icon.dropFirst(3))).foregroundStyle(Color(hex: item.colorHex ?? "#8A6BD1"))
                        .font(.caption)
                } else {
                    Text(icon).font(.caption)
                }
            }
            Text(item.title)
                .font(.subheadline)
                .minimumScaleFactor(0.85)
                .strikethrough(item.isDone)
                .foregroundStyle(item.isDone ? .secondary : item.isOverdue ? Theme.overdue : .primary)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let progress = item.progress { Text(progress).font(.caption2).foregroundStyle(.secondary) }
        }
    }

    private func emoji(_ kind: AgendaItem.Kind) -> String? {
        switch kind {
        case .habit: return "🌿"
        case .home: return "🏡"
        case .personal: return nil
        }
    }

    private func symbol(_ kind: AgendaItem.Kind) -> String {
        switch kind {
        case .habit: return "leaf.fill"
        case .home: return "house.fill"
        case .personal: return "checklist"
        }
    }

    private func color(_ kind: AgendaItem.Kind) -> Color {
        switch kind {
        case .habit: return Theme.habit
        case .home: return Theme.home
        case .personal: return Theme.personal
        }
    }
}

/// Reads the app's data: the database since 0.7, the JSON file before that.
enum WidgetData {
    static func load() -> NemoState? {
        if CoreDataStore.storeExists, let state = CoreDataStore.open()?.loadState() { return state }
        return NemoStorage.load()
    }
}
