import Foundation

/// 0.35 (her wish): a chore's assignees take turns, "one week the bathroom is yours, the next Matěj's".
///
/// Nobody's turn is ever stored: it is worked out from the chore's shared history, so every iPhone
/// gets the same answer by itself and ticking a chore off (also in an older app) moves it on.
///
/// The rules:
/// - a chore done more often than once a week is one person's for the whole calendar week (Mon–Sun),
///   any other chore changes hands each time it is done;
/// - the turn passes on only when the person whose turn it was did the chore. When it was skipped,
///   or somebody else did it, the same person is up next time;
/// - postponing, or leaving a chore undone, doesn't hand it over;
/// - while someone is away alone (vacation), the next person covers for them.
public struct ChoreRotation: Codable, Hashable, Sendable {
    /// The order, starting with whoever is up on `from`.
    public var memberIDs: [UUID]
    /// The planned day of the first occurrence the order applies to.
    public var from: LocalDate
    /// Who is away and when.
    public var away: [Away]

    public struct Away: Codable, Hashable, Sendable {
        public var memberID: UUID
        public var start: LocalDate
        public var end: LocalDate
    }

    public init(memberIDs: [UUID], from: LocalDate, away: [Away] = []) {
        self.memberIDs = memberIDs
        self.from = from
        self.away = away
    }

    func isAway(_ id: UUID, on day: LocalDate) -> Bool {
        away.contains { $0.memberID == id && $0.start <= day && day <= $0.end }
    }
}

/// The rotation in a record of its own, next to the chore's: an older version of the app rewrites
/// the chore's record without keys it doesn't know, but leaves records of an unknown kind alone.
/// Such a version simply shows the chore as shared by everyone who takes turns.
struct StoredRotation: Codable, Hashable, Sendable {
    /// The chore's id.
    var id: UUID
    var rotation: ChoreRotation

    init?(_ task: TaskItem) {
        guard let rotation = task.rotation else { return nil }
        id = task.id
        self.rotation = rotation
    }
}

extension TaskItem {
    /// Who takes turns, in order; nil when the chore doesn't rotate. `assigneeIDs` decides who is in
    /// (an older app may have changed it), the rotation only adds the order.
    public var rotationOrder: [UUID]? {
        guard kind == .home, let rotation, recurrence != nil else { return nil }
        let order = rotation.memberIDs.filter(assigneeIDs.contains)
        let all = order + assigneeIDs.filter { !order.contains($0) }
        return all.count > 1 ? all : nil
    }

    public var isRotating: Bool { rotationOrder != nil }

    /// Done more often than weekly: the turn lasts a calendar week.
    public var rotatesByWeek: Bool { recurrence.map { ChoreRotation.isByWeek(ChoreInterval(rule: $0)) } ?? false }
}

extension ChoreRotation {
    public static func isByWeek(_ interval: ChoreInterval) -> Bool { interval.unit == .days && interval.count < 7 }
}

extension Planner {
    /// Who has this occurrence: the person whose turn it is, or all of the chore's assignees.
    public func assigneeIDs(for occ: TaskOccurrence) -> [UUID] {
        guard let task = task(occ.taskID) else { return [] }
        guard let order = task.rotationOrder else { return task.assigneeIDs }
        return turns(of: task, order: order).first { $0.occurrenceID == occ.id }.map { [$0.memberID] } ?? task.assigneeIDs
    }

    /// Who will have a chore on a day projected from its rule, if everyone does their turns until then.
    public func assigneeIDs(of taskID: UUID, projectedOn day: LocalDate) -> [UUID] {
        guard let task = task(taskID) else { return [] }
        guard let order = task.rotationOrder else { return task.assigneeIDs }
        return turns(of: task, order: order, projected: projectedDates(of: taskID, through: day)).last.map { [$0.memberID] }
            ?? task.assigneeIDs
    }

    /// Whose turn a rotating chore is now.
    public func currentTurn(of taskID: UUID) -> UUID? {
        guard task(taskID)?.isRotating == true, let open = nextOpenOccurrence(of: taskID) else { return nil }
        return assigneeIDs(for: open).first
    }

    /// Who gets the current turn when the person who has it hands it over.
    public func nextInTurn(of taskID: UUID) -> UUID? {
        guard let order = task(taskID)?.rotationOrder, let now = currentTurn(of: taskID),
              let i = order.firstIndex(of: now) else { return nil }
        return order[(i + 1) % order.count]
    }

    /// Hands the current turn to the next person; the order goes on from them.
    public mutating func passTurn(of taskID: UUID) {
        guard let next = nextInTurn(of: taskID), let i = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        anchorRotation(at: i, startingWith: next)
    }

    /// Starts the order again at the open occurrence.
    mutating func anchorRotation(at i: Int, startingWith first: UUID?) {
        guard let order = tasks[i].rotationOrder else { return }
        let start = first.flatMap(order.firstIndex(of:)) ?? 0
        tasks[i].rotation?.memberIDs = Array(order[start...] + order[..<start])
        if let open = nextOpenOccurrence(of: tasks[i].id) { tasks[i].rotation?.from = open.scheduledDate }
    }

    private struct Turn {
        var occurrenceID: UUID?
        var memberID: UUID
    }

    /// Goes through the chore's occurrences from the start of the rotation and says whose each one is.
    /// With `projected` days, everything still open counts as done by whoever has it.
    private func turns(of task: TaskItem, order: [UUID], projected: [LocalDate]? = nil) -> [Turn] {
        guard let rotation = task.rotation else { return [] }
        let occs = occurrences.filter { $0.taskID == task.id && $0.scheduledDate >= rotation.from }
            .sorted { ($0.scheduledDate, $0.id.uuidString) < ($1.scheduledDate, $1.id.uuidString) }
        let byWeek = task.rotatesByWeek
        var up = 0
        var didTheirs = false
        var previous: LocalDate?
        var result: [Turn] = []

        func add(_ id: UUID?, _ day: LocalDate, done: (UUID) -> Bool) {
            if let previous, !byWeek || previous.startOfWeek != day.startOfWeek {
                if didTheirs { up = (up + 1) % order.count }
                didTheirs = false
            }
            previous = day
            let covering = (0..<order.count).map { order[(up + $0) % order.count] }.first { !rotation.isAway($0, on: day) }
            result.append(Turn(occurrenceID: id, memberID: covering ?? order[up]))
            if done(order[up]) { didTheirs = true }
        }

        for occ in occs {
            add(occ.id, occ.scheduledDate) { member in
                if occ.isOpen { return projected != nil }
                return occ.status == .done && (occ.closedBy == nil || occ.closedBy == member)
            }
        }
        for day in projected ?? [] { add(nil, day) { _ in true } }
        return result
    }
}
