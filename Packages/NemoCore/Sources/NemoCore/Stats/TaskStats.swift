import Foundation

public struct TaskStatsSummary: Sendable, Hashable {
    public var created: Int
    public var done: Int
    public var skipped: Int
    /// Still open and past their day ("nesplněno").
    public var overdue: Int
    /// Occurrences that were postponed at least once (any final state).
    public var postponed: Int
    /// done / (done + overdue); skipped ones are left out. nil when nothing to judge.
    public var successRate: Double?
    /// Average days between the planned day and the day it was done (0 = on time).
    public var averageDelayDays: Double?
}

public struct CountByKey: Identifiable, Sendable, Hashable {
    public var id: String { key }
    public var key: String
    public var count: Int
}

public struct MonthRate: Identifiable, Sendable, Hashable {
    public var id: String { "\(year)-\(month)" }
    public var year: Int
    public var month: Int
    public var done: Int
    public var overdueOrMissed: Int
    public var rate: Double? { done + overdueOrMissed > 0 ? Double(done) / Double(done + overdueOrMissed) : nil }
}

/// Statistics over task occurrences. Done, skipped, postponed and overdue are always counted separately.
public enum TaskStats {

    public static func summary(planner: Planner, kind: TaskItem.Kind?, from: LocalDate, through today: LocalDate,
                               timeZone: TimeZone = .current) -> TaskStatsSummary {
        let taskIDs = Set(planner.activeTasks.filter { kind == nil || $0.kind == kind }.map(\.id))
        let occs = planner.occurrences.filter {
            taskIDs.contains($0.taskID) && $0.effectiveDate >= from && $0.effectiveDate <= today
        }
        let done = occs.filter { $0.status == .done }
        let skipped = occs.filter { $0.status == .skipped }.count
        let overdue = occs.filter { $0.isOverdue(today: today) }.count
        let postponed = occs.filter(\.wasPostponed).count
        let delays = done.compactMap { o -> Int? in
            guard let closed = o.closedAt else { return nil }
            return max(0, o.scheduledDate.days(until: LocalDate(date: closed, timeZone: timeZone)))
        }
        let created = planner.activeTasks.filter {
            (kind == nil || $0.kind == kind) && LocalDate(date: $0.createdAt, timeZone: timeZone) >= from
        }.count
        let judged = done.count + overdue
        return TaskStatsSummary(
            created: created,
            done: done.count,
            skipped: skipped,
            overdue: overdue,
            postponed: postponed,
            successRate: judged > 0 ? Double(done.count) / Double(judged) : nil,
            averageDelayDays: delays.isEmpty ? nil : Double(delays.reduce(0, +)) / Double(delays.count)
        )
    }

    /// Completed household chores per room name.
    public static func doneByRoom(planner: Planner, rooms: [Room], from: LocalDate, through: LocalDate) -> [CountByKey] {
        let names = Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0.name) })
        var counts: [String: Int] = [:]
        for occ in planner.occurrences where occ.status == .done && occ.effectiveDate >= from && occ.effectiveDate <= through {
            guard let task = planner.task(occ.taskID), task.kind == .home, let roomID = task.roomID,
                  let name = names[roomID] else { continue }
            counts[name, default: 0] += 1
        }
        return counts.map { CountByKey(key: $0.key, count: $0.value) }.sorted { $0.count > $1.count }
    }

    /// Completed household chores per member (who actually did it).
    public static func doneByMember(planner: Planner, members: [HouseholdMember], from: LocalDate,
                                    through: LocalDate) -> [CountByKey] {
        let names = Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0.displayName) })
        var counts: [String: Int] = [:]
        for occ in planner.occurrences where occ.status == .done && occ.effectiveDate >= from && occ.effectiveDate <= through {
            guard let task = planner.task(occ.taskID), task.kind == .home else { continue }
            let name = occ.closedBy.flatMap { names[$0] } ?? "Neznámý"
            counts[name, default: 0] += 1
        }
        return counts.map { CountByKey(key: $0.key, count: $0.value) }.sorted { $0.count > $1.count }
    }

    /// How many times each chore was done in the window.
    public static func doneByTask(planner: Planner, kind: TaskItem.Kind, from: LocalDate, through: LocalDate) -> [CountByKey] {
        var counts: [String: Int] = [:]
        for occ in planner.occurrences where occ.status == .done && occ.effectiveDate >= from && occ.effectiveDate <= through {
            guard let task = planner.task(occ.taskID), task.kind == kind, !task.isDeleted else { continue }
            counts[task.title, default: 0] += 1
        }
        return counts.map { CountByKey(key: $0.key, count: $0.value) }.sorted { $0.count > $1.count }
    }

    /// Done vs. overdue household chores per calendar month.
    public static func monthlyRates(planner: Planner, kind: TaskItem.Kind?, months: Int, today: LocalDate) -> [MonthRate] {
        (0..<months).reversed().map { back in
            let monthStart = today.startOfMonth.adding(months: -back)
            let monthEnd = min(monthStart.endOfMonth, today)
            let occs = planner.liveOccurrences.filter { occ in
                guard occ.effectiveDate >= monthStart && occ.effectiveDate <= monthEnd else { return false }
                return kind == nil || planner.task(occ.taskID)?.kind == kind
            }
            return MonthRate(year: monthStart.year, month: monthStart.month,
                             done: occs.filter { $0.status == .done }.count,
                             overdueOrMissed: occs.filter { $0.isOverdue(today: today) }.count)
        }
    }
}
