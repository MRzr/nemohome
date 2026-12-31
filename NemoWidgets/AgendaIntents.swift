import AppIntents
import WidgetKit
import NemoCore

/// What the widget lists.
enum WidgetContent: String, AppEnum {
    case all, habits, home, personal

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Obsah"
    static let caseDisplayRepresentations: [WidgetContent: DisplayRepresentation] = [
        .all: "Vše",
        .habits: "Návyky",
        .home: "Domov",
        .personal: "Připomínky",
    ]

    var kinds: Set<AgendaItem.Kind> {
        switch self {
        case .all: return Set(AgendaItem.Kind.allCases)
        case .habits: return [.habit]
        case .home: return [.home]
        case .personal: return [.personal]
        }
    }
}

enum WidgetSort: String, AppEnum {
    case together, alphabet, category

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Řazení"
    static let caseDisplayRepresentations: [WidgetSort: DisplayRepresentation] = [
        .together: "Vše dohromady",
        .alphabet: "Abecedně",
        .category: "Podle kategorií",
    ]

    var agendaSort: AgendaSort {
        switch self {
        case .together: return .together
        case .alphabet: return .alphabet
        case .category: return .category
        }
    }
}

/// A household member to filter by.
struct MemberEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Osoba"
    static let defaultQuery = MemberQuery()

    var id: UUID
    var name: String
    var emoji: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(emoji) \(name)") }
}

struct MemberQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [MemberEntity] {
        try await suggestedEntities().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [MemberEntity] {
        (WidgetData.load()?.usedMembers(deviceMemberID: NemoStorage.deviceMemberID) ?? [])
            .map { MemberEntity(id: $0.id, name: $0.displayName, emoji: $0.avatarEmoji) }
    }
}

/// The widget's settings (long press → Upravit widget).
struct AgendaConfigIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Dnešní přehled"
    static let description = IntentDescription("Vyber, co se má ve widgetu zobrazovat.")

    @Parameter(title: "Obsah", default: .all)
    var content: WidgetContent

    @Parameter(title: "Řazení", default: .together)
    var sort: WidgetSort

    @Parameter(title: "Osoba (prázdné = všichni)")
    var person: MemberEntity?

    @Parameter(title: "Zobrazit splněné", default: false)
    var showDone: Bool
}

/// Ticks an item off right from the widget (or undoes it).
struct ToggleItemIntent: AppIntent {
    static let title: LocalizedStringResource = "Odškrtnout"
    static let isDiscoverable = false

    @Parameter(title: "Položka")
    var itemID: String

    init() {}
    init(itemID: String) { self.itemID = itemID }

    func perform() async throws -> some IntentResult {
        // The database since 0.7; the JSON file only if the database isn't there.
        let database = CoreDataStore.storeExists ? CoreDataStore.open() : nil
        let before = (try? database?.loadRecords()) ?? []
        guard var state = database != nil ? RecordCodec.state(from: before)?.state : NemoStorage.load() else {
            return .result()
        }
        let today = LocalDate.today()
        let me = state.currentMember?.id
        let raw = String(itemID.dropFirst(2))
        guard let id = UUID(uuidString: raw) else { return .result() }

        if itemID.hasPrefix("h-"), let habit = state.planner.habits.first(where: { $0.id == id }) {
            // A habit moved over from an earlier day is ticked off on that day.
            let day = state.planner.habitDay(habit, today: today) ?? today
            let done = Set(state.planner.habitCompletions
                .filter { $0.habitID == id && $0.date == day && $0.status == .done }.map(\.slot)).count
            if done >= habit.timesPerDay {
                for slot in 0..<habit.timesPerDay { state.planner.setHabit(id, on: day, slot: slot, status: nil) }
            } else {
                state.planner.setHabit(id, on: day, slot: done, status: .done)
            }
        } else if itemID.hasPrefix("s-") {
            // Shopping list: bought.
            ShoppingList.markBought(id, in: &state.shopping)
        } else if itemID.hasPrefix("t-"), let occ = state.planner.occurrence(id) {
            if occ.isOpen {
                _ = try? state.planner.complete(id, on: today, by: me)
            } else {
                try? state.planner.reopen(id, by: me)
            }
        }
        if let database {
            try database.apply(RecordCodec.changes(from: before, to: try RecordCodec.records(from: state)))
        } else {
            try NemoStorage.save(state)
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
