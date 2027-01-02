import Foundation

/// What the morning notification should contain: which kinds of things, and whether it only
/// counts them ("3 návyky") or lists them (each item on its own line). Set in Settings.
public struct MorningContent: Codable, Hashable, Sendable {
    public enum Style: String, Codable, CaseIterable, Sendable {
        case count, list
        public var czech: String { self == .count ? "Jen počet" : "Výpis" }
    }

    public var habits: Bool
    public var home: Bool
    public var reminders: Bool
    public var shopping: Bool
    public var style: Style

    public init(habits: Bool = true, home: Bool = true, reminders: Bool = true, shopping: Bool = false,
                style: Style = .count) {
        self.habits = habits
        self.home = home
        self.reminders = reminders
        self.shopping = shopping
        self.style = style
    }

    public var isEmpty: Bool { !habits && !home && !reminders && !shopping }
}

extension NotificationSettings {
    /// The morning notification's content (defaults for settings saved before it existed).
    public var morning: MorningContent {
        get { morningContent ?? MorningContent() }
        set { morningContent = newValue }
    }
}

/// Builds the morning notification for one day from the chosen content.
public enum MorningMessage {
    public static let title = "Dobré ráno! ☀️"

    /// "• name" lines in first-seen order; repeated names are merged as "• name (3×)".
    static func bulleted(_ names: [String]) -> [String] {
        var order: [String] = []
        var counts: [String: Int] = [:]
        for name in names {
            if counts[name] == nil { order.append(name) }
            counts[name, default: 0] += 1
        }
        return order.map { name in
            let n = counts[name] ?? 1
            return n > 1 ? "• \(name) (\(n)×)" : "• \(name)"
        }
    }

    /// nil when there is nothing to say for the chosen kinds (no notification that day).
    public static func build(planner: Planner, today: LocalDate, memberID: UUID?, shopping: [ShoppingItem],
                             content: MorningContent) -> (title: String, body: String)? {
        let habitNames = content.habits ? planner.habits.filter { habit in
            guard let day = planner.habitDay(habit, today: today) else { return false }
            let status = HabitStats.status(of: habit, on: day, today: today, completions: planner.habitCompletions)
            return status == .pending || status == .partial || status == .missed
        }.map(\.name) : []

        // The same things as on Dnes: whatever was left undone earlier and reminders without a date too,
        // but nothing that only someone else has to do.
        func mine(_ occ: TaskOccurrence) -> Bool {
            let assignees = planner.assigneeIDs(for: occ)
            guard !assignees.isEmpty, let memberID else { return true }
            return assignees.contains(memberID)
        }
        func titles(_ kind: TaskItem.Kind) -> [String] {
            planner.shownOccurrences(on: today, today: today)
                .filter(\.isOpen)
                .sorted { $0.effectiveDate < $1.effectiveDate }
                .compactMap { occ in
                    guard let task = planner.task(occ.taskID), task.kind == kind, mine(occ) else { return nil }
                    let title = occ.overrideTitle ?? task.title
                    guard !occ.isUndated, let time = occ.overrideTime ?? task.dueTime else { return title }
                    return "\(title) \(time.czechAt)"
                }
        }
        let homeNames = content.home ? titles(.home) : []
        let reminderNames = content.reminders ? titles(.reminder) : []
        let shoppingNames = content.shopping ? ShoppingList.aisles(shopping).flatMap { $0.items.map(\.name) } : []

        if habitNames.isEmpty && homeNames.isEmpty && reminderNames.isEmpty && shoppingNames.isEmpty { return nil }

        let body: String
        switch content.style {
        case .count:
            var parts: [String] = []
            if !habitNames.isEmpty { parts.append(Czech.count(habitNames.count, "návyk", "návyky", "návyků")) }
            if !homeNames.isEmpty {
                parts.append(Czech.count(homeNames.count, "úkol v domácnosti", "úkoly v domácnosti", "úkolů v domácnosti"))
            }
            if !reminderNames.isEmpty {
                parts.append(Czech.count(reminderNames.count, "připomínka", "připomínky", "připomínek"))
            }
            var sentences: [String] = []
            // "čeká 1 návyk", "čekají 2 návyky", "čeká 5 návyků": by the first number.
            let first = [habitNames.count, homeNames.count, reminderNames.count].first { $0 > 0 } ?? 0
            let waits = Czech.plural(first, "čeká", "čekají", "čeká")
            if !parts.isEmpty { sentences.append("Dnes tě \(waits) " + Czech.list(parts) + ". Zvládneš to!") }
            if !shoppingNames.isEmpty {
                let verb = Czech.plural(shoppingNames.count, "je", "jsou", "je")
                sentences.append("V nákupním seznamu \(verb) "
                                 + Czech.count(shoppingNames.count, "položka", "položky", "položek") + ".")
            }
            body = sentences.joined(separator: " ")
        case .list:
            // One item per line under each heading; the same task in several rooms shows once with "(3×)".
            var blocks: [String] = []
            func block(_ heading: String, _ names: [String]) {
                guard !names.isEmpty else { return }
                blocks.append(([heading] + bulleted(names)).joined(separator: "\n"))
            }
            block("🌿 Návyky", habitNames)
            block("🏡 Domov", homeNames)
            block("📝 Připomínky", reminderNames)
            block("🛒 Nákup", shoppingNames)
            body = blocks.joined(separator: "\n")
        }
        return (title, body)
    }
}
