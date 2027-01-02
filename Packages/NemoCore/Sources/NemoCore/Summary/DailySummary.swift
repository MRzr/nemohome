import Foundation

/// What today holds, used by the Today header and the morning notification.
public struct DailySummary: Sendable, Hashable {
    public var habitsTotal: Int
    public var habitsDone: Int
    public var remindersTotal: Int
    public var remindersDone: Int
    public var homeTotal: Int
    public var homeDone: Int
    public var importantReminders: Int
    public var overdue: Int

    public var total: Int { habitsTotal + remindersTotal + homeTotal }
    public var done: Int { habitsDone + remindersDone + homeDone }
    public var remaining: Int { total - done }
    public var progress: Double { total == 0 ? 0 : Double(done) / Double(total) }

    public static func build(planner: Planner, today: LocalDate, memberID: UUID?) -> DailySummary {
        let habits = planner.habits.filter { !$0.isArchived }
        var habitsTotal = 0, habitsDone = 0
        for habit in habits {
            guard let day = planner.habitDay(habit, today: today) else { continue }
            let status = HabitStats.status(of: habit, on: day, today: today, completions: planner.habitCompletions)
            switch status {
            case .done: habitsTotal += 1; habitsDone += 1
            case .pending, .partial, .missed: habitsTotal += 1
            default: break
            }
        }
        func mine(_ occ: TaskOccurrence) -> Bool {
            guard let task = planner.task(occ.taskID) else { return false }
            // Household chores assigned to someone else are not "mine".
            if task.kind == .home, !task.assigneeIDs.isEmpty, let memberID { return planner.assigneeIDs(for: occ).contains(memberID) }
            return true
        }
        let todayOpen = planner.openOccurrences(on: today).filter(mine)
        let todayClosed = planner.closedOccurrences(on: today).filter { mine($0) && $0.status == .done }
        func kind(_ o: TaskOccurrence) -> TaskItem.Kind? { planner.task(o.taskID)?.kind }

        let remindersOpen = todayOpen.filter { kind($0) == .reminder }
        let homeOpen = todayOpen.filter { kind($0) == .home }
        let remindersDone = todayClosed.filter { kind($0) == .reminder }.count
        let homeDone = todayClosed.filter { kind($0) == .home }.count
        let important = remindersOpen.filter { planner.task($0.taskID)?.priority == .high }.count

        return DailySummary(
            habitsTotal: habitsTotal, habitsDone: habitsDone,
            remindersTotal: remindersOpen.count + remindersDone, remindersDone: remindersDone,
            homeTotal: homeOpen.count + homeDone, homeDone: homeDone,
            importantReminders: important,
            overdue: planner.overdueOccurrences(today: today).filter(mine).count
        )
    }

    /// The morning notification text, e.g.
    /// "Dnes tě čeká: 3 návyky, 2 úkoly v domácnosti a 1 důležitá připomínka. Celkem 6 úkolů. Zvládneš to!"
    public var morningMessage: (title: String, body: String) {
        let title = "Dobré ráno! ☀️"
        let openHabits = habitsTotal - habitsDone
        let openHome = homeTotal - homeDone
        let openReminders = remindersTotal - remindersDone
        var parts: [String] = []
        if openHabits > 0 { parts.append(Czech.count(openHabits, "návyk", "návyky", "návyků")) }
        if openHome > 0 { parts.append(Czech.count(openHome, "úkol v domácnosti", "úkoly v domácnosti", "úkolů v domácnosti")) }
        if openReminders > 0 {
            if importantReminders > 0 && importantReminders == openReminders {
                parts.append(Czech.count(openReminders, "důležitá připomínka", "důležité připomínky", "důležitých připomínek"))
            } else {
                parts.append(Czech.count(openReminders, "připomínka", "připomínky", "připomínek"))
            }
        }
        let open = openHabits + openHome + openReminders
        var body: String
        if parts.isEmpty {
            body = "Dnes nemáš nic naplánováno. Užij si den!"
        } else {
            body = "Dnes tě čeká " + Czech.list(parts) + ". Celkem " + Czech.count(open, "úkol", "úkoly", "úkolů") + ". Zvládneš to!"
        }
        if overdue > 0 {
            body += " + " + Czech.count(overdue, "úkol po termínu", "úkoly po termínu", "úkolů po termínu") + "."
        }
        return (title, body)
    }
}

public enum Czech {
    /// Czech plural: 1 → one, 2–4 → few, else many.
    public static func count(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        "\(n) " + plural(n, one, few, many)
    }

    public static func plural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        switch n {
        case 1: return one
        case 2...4: return few
        default: return many
        }
    }

    public static func list(_ items: [String]) -> String {
        guard items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " a " + items.last!
    }
}
