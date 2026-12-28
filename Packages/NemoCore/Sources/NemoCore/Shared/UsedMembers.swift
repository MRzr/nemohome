import Foundation

extension NemoState {
    /// Active members without unused duplicates. Joining a household can leave a second
    /// "Barbora" or "Matěj" from the household each iPhone had before; a namesake that nobody
    /// ever used (no done chores, assignments, goals, cards…) is hidden. If none of the namesakes
    /// was used, the first one stays.
    public func usedMembers(deviceMemberID: UUID?) -> [HouseholdMember] {
        let active = members.filter { $0.status == .active }
        var used = Set<UUID>()
        if let deviceMemberID { used.insert(deviceMemberID) }
        for o in planner.occurrences { if let id = o.closedBy { used.insert(id) } }
        for e in planner.events { if let id = e.actorID { used.insert(id) } }
        for t in planner.tasks {
            used.formUnion(t.assigneeIDs)
            if let id = t.createdBy { used.insert(id) }
        }
        for g in goals { if let id = g.ownerID { used.insert(id) } }
        for c in loyaltyCards { if let id = c.addedBy { used.insert(id) } }
        for o in occasions { if let id = o.createdBy { used.insert(id) } }

        let byName = Dictionary(grouping: active) { ShoppingItem.key($0.displayName) }
        return active.filter { member in
            let namesakes = byName[ShoppingItem.key(member.displayName)] ?? [member]
            guard namesakes.count > 1 else { return true }
            if used.contains(member.id) { return true }
            return !namesakes.contains { used.contains($0.id) } && namesakes.first?.id == member.id
        }
    }

    /// "Barbora a Matěj", the person using this device first; nil unless exactly two people use the household.
    public func coupleNames(deviceMemberID: UUID?) -> String? {
        let used = usedMembers(deviceMemberID: deviceMemberID)
        guard used.count == 2 else { return nil }
        let mine = used.filter { $0.id == deviceMemberID }
        return Czech.list((mine + used.filter { $0.id != deviceMemberID }).map(\.displayName))
    }
}
