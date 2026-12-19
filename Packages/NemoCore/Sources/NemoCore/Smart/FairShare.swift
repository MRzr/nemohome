import Foundation

/// Who should take the next household chore so the work stays even.
public enum FairShare {
    public struct Load: Identifiable, Hashable, Sendable {
        public var id: UUID { memberID }
        public let memberID: UUID
        /// Household chores done in the window.
        public let done: Int
        /// Open recurring chores assigned only to them.
        public let assigned: Int
        public var score: Int { done + assigned }
    }

    public static let windowDays = 30

    public static func loads(planner: Planner, members: [HouseholdMember], today: LocalDate) -> [Load] {
        let since = today.adding(days: -(windowDays - 1))
        let homeTasks = planner.activeTasks.filter { $0.kind == .home }
        let homeIDs = Set(homeTasks.map(\.id))
        let doneOccs = planner.occurrences.filter {
            $0.status == .done && homeIDs.contains($0.taskID) && $0.effectiveDate >= since && $0.effectiveDate <= today
        }
        return members.filter { $0.status == .active }.map { member in
            Load(memberID: member.id,
                 done: doneOccs.filter { $0.closedBy == member.id }.count,
                 assigned: homeTasks.filter { $0.assigneeIDs == [member.id] }.count)
        }
    }

    /// The member with the least work lately (ties: fewer chores assigned, then member order).
    /// Nil when there is nobody to choose between.
    public static func suggestion(planner: Planner, members: [HouseholdMember], today: LocalDate) -> Load? {
        let all = loads(planner: planner, members: members, today: today)
        guard all.count > 1 else { return nil }
        return all.enumerated().min { a, b in
            (a.element.score, a.element.assigned, a.offset) < (b.element.score, b.element.assigned, b.offset)
        }?.element
    }
}
