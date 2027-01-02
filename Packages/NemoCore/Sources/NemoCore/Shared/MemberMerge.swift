import Foundation

/// Merging duplicate profiles. Joining a household could leave two "Matěj": one from the household
/// his iPhone had before and one from the shared household. Chores assigned to one didn't show for
/// the other. Profiles with the same name are merged into one: everything that pointed at the
/// duplicate (assignments, history, goals, cards, shopping, check-ups…) moves to the kept profile.
/// Nothing is deleted: the duplicate stays stored as removed with `mergedInto`.
///
/// The kept profile is chosen only from shared data (the most used one, then the lower id), so
/// both iPhones always pick the same one and running it again changes nothing.
extension NemoState {
    /// Duplicate id → kept id, for namesakes still active and for profiles merged earlier.
    public func memberMergeMap() -> [UUID: UUID] {
        var map: [UUID: UUID] = [:]
        for m in members { if let target = m.mergedInto, target != m.id { map[m.id] = target } }

        let active = members.filter { $0.status == .active && $0.mergedInto == nil }
        let usage = memberUsage()
        let groups = Dictionary(grouping: active) { ShoppingItem.key($0.displayName) }
        for (key, namesakes) in groups where namesakes.count > 1 && !key.isEmpty {
            let keeper = namesakes.max { a, b in
                let ua = usage[a.id, default: 0], ub = usage[b.id, default: 0]
                if ua != ub { return ua < ub }
                return a.id.uuidString > b.id.uuidString
            }!
            for m in namesakes where m.id != keeper.id { map[m.id] = keeper.id }
        }
        // Follow chains (A → B → C) so every id lands on a profile that is kept.
        for (from, _) in map {
            var to = map[from]!
            var seen: Set<UUID> = [from]
            while let next = map[to], seen.insert(to).inserted { to = next }
            map[from] = to
        }
        return map
    }

    /// Merges duplicates and moves every reference over. Returns true when anything changed.
    @discardableResult
    public mutating func mergeDuplicateMembers() -> Bool {
        let map = memberMergeMap()
        guard !map.isEmpty else { return false }
        var changed = false
        for i in members.indices {
            if let target = map[members[i].id], members[i].mergedInto != target || members[i].status != .removed {
                members[i].mergedInto = target
                members[i].status = .removed
                members[i].isCurrentUser = false
                changed = true
            }
        }
        changed = remapMembers(map) || changed
        return changed
    }

    /// How much each profile is used in the shared data.
    func memberUsage() -> [UUID: Int] {
        var n: [UUID: Int] = [:]
        for t in planner.tasks {
            for id in t.assigneeIDs { n[id, default: 0] += 1 }
            if let id = t.createdBy { n[id, default: 0] += 1 }
        }
        for o in planner.occurrences { if let id = o.closedBy { n[id, default: 0] += 1 } }
        for e in planner.events { if let id = e.actorID { n[id, default: 0] += 1 } }
        for g in goals { if let id = g.ownerID { n[id, default: 0] += 1 } }
        for c in loyaltyCards { if let id = c.addedBy { n[id, default: 0] += 1 } }
        for s in shopping { if let id = s.addedBy { n[id, default: 0] += 1 } }
        n[household.ownerMemberID, default: 0] += 1
        return n
    }

    private mutating func remapMembers(_ map: [UUID: UUID]) -> Bool {
        var changed = false
        func m(_ id: UUID) -> UUID { map[id] ?? id }
        func m(_ id: UUID?) -> UUID? { id.map { map[$0] ?? $0 } }
        func m(_ ids: [UUID]) -> [UUID] {
            var seen = Set<UUID>()
            return ids.map { map[$0] ?? $0 }.filter { seen.insert($0).inserted }
        }
        func set<T: Equatable>(_ value: inout T, _ new: T) {
            if value != new { value = new; changed = true }
        }

        set(&household.ownerMemberID, m(household.ownerMemberID))
        for i in planner.tasks.indices {
            set(&planner.tasks[i].assigneeIDs, m(planner.tasks[i].assigneeIDs))
            if var rotation = planner.tasks[i].rotation {
                rotation.memberIDs = m(rotation.memberIDs)
                for j in rotation.away.indices { rotation.away[j].memberID = m(rotation.away[j].memberID) }
                set(&planner.tasks[i].rotation, rotation)
            }
            set(&planner.tasks[i].createdBy, m(planner.tasks[i].createdBy))
        }
        for i in planner.occurrences.indices { set(&planner.occurrences[i].closedBy, m(planner.occurrences[i].closedBy)) }
        for i in planner.events.indices { set(&planner.events[i].actorID, m(planner.events[i].actorID)) }
        for i in nudges.indices {
            set(&nudges[i].from, m(nudges[i].from))
            set(&nudges[i].to, m(nudges[i].to))
        }
        for i in shopping.indices { set(&shopping[i].addedBy, m(shopping[i].addedBy)) }
        for i in occasions.indices { set(&occasions[i].createdBy, m(occasions[i].createdBy)) }
        for i in loyaltyCards.indices { set(&loyaltyCards[i].addedBy, m(loyaltyCards[i].addedBy)) }
        for i in goals.indices {
            set(&goals[i].ownerID, m(goals[i].ownerID))
            for j in goals[i].checkIns.indices { set(&goals[i].checkIns[j].memberID, m(goals[i].checkIns[j].memberID)) }
        }
        for i in checkups.indices {
            set(&checkups[i].personID, m(checkups[i].personID))
            set(&checkups[i].createdBy, m(checkups[i].createdBy))
        }
        for i in checkupRecipients.indices {
            set(&checkupRecipients[i].memberIDs, m(checkupRecipients[i].memberIDs))
            // The duplicate's own setting moves over only if the kept profile has none.
            let id = checkupRecipients[i].id
            if let target = map[id], !checkupRecipients.contains(where: { $0.id == target }) {
                set(&checkupRecipients[i].id, target)
            }
        }
        for i in healthInfos.indices {
            let id = healthInfos[i].id
            if let target = map[id], !healthInfos.contains(where: { $0.id == target }) {
                set(&healthInfos[i].id, target)
            }
        }
        return changed
    }
}
