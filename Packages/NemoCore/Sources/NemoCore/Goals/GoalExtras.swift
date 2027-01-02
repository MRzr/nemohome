import Foundation

/// What 0.34 added to a goal: dates of its steps and an early finish.
///
/// Kept in a record of its own, next to the goal's. An older version of the app that shares the
/// goal rewrites the goal's record and would drop keys it doesn't know; records of an unknown kind
/// it leaves alone. So the goal's own record never changes its shape.
struct GoalExtras: Codable, Hashable, Sendable {
    /// The goal's id.
    var id: UUID
    /// Step id → date.
    var stepDates: [String: LocalDate]
    var finishedOn: LocalDate?

    /// Nil when the goal has nothing extra.
    init?(_ goal: Goal) {
        let dated = goal.milestones.compactMap { step in step.dueOn.map { (step.id.uuidString, $0) } }
        guard !dated.isEmpty || goal.finishedOn != nil else { return nil }
        id = goal.id
        stepDates = Dictionary(dated, uniquingKeysWith: { a, _ in a })
        finishedOn = goal.finishedOn
    }

    func applied(to goal: Goal) -> Goal {
        var g = goal
        for i in g.milestones.indices { g.milestones[i].dueOn = stepDates[g.milestones[i].id.uuidString] }
        g.finishedOn = finishedOn
        return g
    }
}

extension Goal {
    var withoutExtras: Goal {
        var g = self
        for i in g.milestones.indices { g.milestones[i].dueOn = nil }
        g.finishedOn = nil
        return g
    }
}
