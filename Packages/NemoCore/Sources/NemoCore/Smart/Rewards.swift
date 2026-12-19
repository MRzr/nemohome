import Foundation

/// Nemo's shells and badges: one shell for every task or habit check-in done, badges for milestones.
public struct Badge: Identifiable, Hashable, Sendable {
    public let id: String
    public let emoji: String
    public let title: String
    public let detail: String
    /// 0…1; 1 = earned.
    public let progress: Double
    public var isEarned: Bool { progress >= 1 }
}

public enum Rewards {
    /// Shells of one member: their household and shared tasks done, plus this phone's own
    /// reminders and habit check-ins (those are private, so they are always "mine").
    public static func shells(planner: Planner, memberID: UUID?) -> Int {
        let tasks = planner.occurrences.filter { occ in
            guard occ.status == .done, let task = planner.task(occ.taskID) else { return false }
            if task.kind == .home || task.isShared { return occ.closedBy == nil || occ.closedBy == memberID }
            return true
        }.count
        let habits = planner.habitCompletions.filter { $0.status == .done }.count
        return tasks + habits
    }

    public static func badges(planner: Planner, memberID: UUID?, today: LocalDate) -> [Badge] {
        let shells = shells(planner: planner, memberID: memberID)
        let homeDone = planner.occurrences.filter { occ in
            occ.status == .done && (occ.closedBy == nil || occ.closedBy == memberID)
                && planner.task(occ.taskID)?.kind == .home
        }
        let rooms = Set(homeDone.compactMap { planner.task($0.taskID)?.roomID }).count
        let longest = planner.habits.map {
            HabitStats.summary(of: $0, today: today, completions: planner.habitCompletions).longestStreak
        }.max() ?? 0
        let onTime = homeDone.filter { occ in
            guard let closed = occ.closedAt else { return false }
            return LocalDate(date: closed) <= occ.scheduledDate
        }.count

        func badge(_ id: String, _ emoji: String, _ title: String, _ detail: String, _ value: Int, _ goal: Int) -> Badge {
            Badge(id: id, emoji: emoji, title: title, detail: detail, progress: min(1, Double(value) / Double(goal)))
        }
        return [
            badge("first", "🐟", "První šplouchnutí", "Splň první úkol nebo návyk", shells, 1),
            badge("shells50", "🐚", "Sběratel mušlí", "Nasbírej 50 mušlí", shells, 50),
            badge("shells200", "🦀", "Mušlový poklad", "Nasbírej 200 mušlí", shells, 200),
            badge("streak7", "🔥", "Týden v kuse", "Drž návyk 7 dní za sebou", longest, 7),
            badge("streak30", "🐢", "Vytrvalá želva", "Drž návyk 30 dní za sebou", longest, 30),
            badge("home25", "🧽", "Čistá ploutvička", "Udělej 25 úkolů doma", homeDone.count, 25),
            badge("rooms5", "🏠", "Všude doma", "Ukliď v 5 různých místnostech", rooms, 5),
            badge("ontime10", "⏰", "Včas jako příliv", "10 úkolů doma v den termínu", onTime, 10),
        ]
    }
}
