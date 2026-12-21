import Foundation

extension Planner {
    /// Household chores that went to the trash together in one go (many within a few seconds)
    /// recently, while their rooms still exist: the signature of the old 0.3 "remove demo chores"
    /// step that ran again on a fresh install and emptied Domov for the whole household.
    public func massDeletedHomeTasks(existingRooms: Set<UUID>, now: Date = Date(),
                                     withinDays days: Double = 7, minimum: Int = 3) -> [UUID] {
        let since = now.addingTimeInterval(-days * 86_400)
        let deleted = tasks.filter { task in
            guard task.kind == .home, let at = task.deletedAt, at >= since else { return false }
            return task.roomID.map(existingRooms.contains) ?? true
        }.sorted { $0.deletedAt! < $1.deletedAt! }
        // Clusters of deletions no more than 5 seconds apart.
        var clusters: [[TaskItem]] = []
        for task in deleted {
            if let last = clusters.last?.last, task.deletedAt!.timeIntervalSince(last.deletedAt!) <= 5 {
                clusters[clusters.count - 1].append(task)
            } else {
                clusters.append([task])
            }
        }
        return clusters.filter { $0.count >= minimum }.flatMap { $0.map(\.id) }
    }
}
