import Foundation

/// One row in the persistent store (Core Data now, CloudKit later).
///
/// Each domain value is stored as its own record so that sync and conflict
/// resolution work per item: two people ticking off different chores never
/// overwrite each other. The payload is the value's JSON, so the domain model
/// stays in plain Swift and is fully unit-tested.
public struct StoredRecord: Hashable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case household, member, room, category, task, occurrence, event, habit, habitCompletion, settings, nudge, shopping, occasion, loyaltyCard, goal, checkup, checkupPerson, healthInfo, checkupRecipients, togetherDate, cleanerTask, goalExtras, goalReflection, choreRotation
    }

    public var id: UUID
    public var kind: Kind
    /// True for records that belong to the shared household (synced to everyone who joins it).
    /// Habits, personal reminders and settings stay private.
    public var isShared: Bool
    public var payload: Data

    public init(id: UUID, kind: Kind, isShared: Bool, payload: Data) {
        self.id = id
        self.kind = kind
        self.isShared = isShared
        self.payload = payload
    }

    public var key: String { "\(kind.rawValue)/\(id.uuidString)" }
}

/// What has to be written to make the store match a new state.
public struct RecordChanges: Sendable {
    public var upserts: [StoredRecord]
    public var deletions: [StoredRecord]
    public var isEmpty: Bool { upserts.isEmpty && deletions.isEmpty }
}

public enum RecordCodec {
    /// The fixed id of the single settings record.
    public static let settingsID = UUID(uuidString: "00000000-0000-0000-0000-00000000005E")!

    private static func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        return e
    }

    /// Splits a state into records.
    public static func records(from state: NemoState) throws -> [StoredRecord] {
        let enc = encoder()
        var result: [StoredRecord] = []
        func add<T: Encodable>(_ value: T, _ id: UUID, _ kind: StoredRecord.Kind, _ shared: Bool) throws {
            result.append(StoredRecord(id: id, kind: kind, isShared: shared, payload: try enc.encode(value)))
        }
        let sharedTasks = Set(state.planner.tasks.filter { $0.kind == .home || $0.isShared }.map(\.id))

        try add(state.household, state.household.id, .household, true)
        for m in state.members { try add(m, m.id, .member, true) }
        for r in state.rooms { try add(r, r.id, .room, true) }
        for (index, c) in state.categories.enumerated() {
            var stamped = c
            stamped.sortIndex = index
            try add(stamped, c.id, .category, false)
        }
        for t in state.planner.tasks {
            var plain = t
            plain.rotation = nil
            try add(plain, t.id, .task, sharedTasks.contains(t.id))
            if let rotation = StoredRotation(t) { try add(rotation, t.id, .choreRotation, sharedTasks.contains(t.id)) }
        }
        for o in state.planner.occurrences { try add(o, o.id, .occurrence, sharedTasks.contains(o.taskID)) }
        for e in state.planner.events { try add(e, e.id, .event, sharedTasks.contains(e.taskID)) }
        for h in state.planner.habits { try add(h, h.id, .habit, false) }
        for c in state.planner.habitCompletions { try add(c, c.id, .habitCompletion, false) }
        try add(state.notificationSettings, settingsID, .settings, false)
        for n in state.nudges { try add(n, n.id, .nudge, true) }
        for item in state.shopping { try add(item, item.id, .shopping, true) }
        for o in state.occasions { try add(o, o.id, .occasion, true) }
        for card in state.loyaltyCards { try add(card, card.id, .loyaltyCard, card.isSharedWithHousehold) }
        for goal in state.goals {
            try add(goal.withoutExtras, goal.id, .goal, goal.shared)
            if let extras = GoalExtras(goal) { try add(extras, goal.id, .goalExtras, goal.shared) }
        }
        for r in state.goalReflections { try add(r, r.id, .goalReflection, false) }
        for c in state.checkups { try add(c, c.id, .checkup, true) }
        for p in state.checkupPersons { try add(p, p.id, .checkupPerson, true) }
        for h in state.healthInfos { try add(h, h.id, .healthInfo, false) }
        for r in state.checkupRecipients { try add(r, r.id, .checkupRecipients, true) }
        for t in state.togetherDates { try add(t, t.id, .togetherDate, true) }
        for t in state.cleanerTasks { try add(t, t.id, .cleanerTask, true) }
        return result
    }

    /// Rebuilds a state from records. Records that can't be decoded are skipped (and reported),
    /// so one damaged item never loses the rest. Returns nil when there is no household yet.
    public static func state(from records: [StoredRecord]) -> (state: NemoState, skipped: Int)? {
        let dec = JSONDecoder()
        var skipped = 0
        func decode<T: Decodable>(_ type: T.Type, _ kind: StoredRecord.Kind) -> [T] {
            records.filter { $0.kind == kind }.compactMap { record in
                do { return try dec.decode(T.self, from: record.payload) } catch { skipped += 1; return nil }
            }
        }
        guard let household = decode(Household.self, .household).first else { return nil }
        let rotations = Dictionary(decode(StoredRotation.self, .choreRotation).map { ($0.id, $0.rotation) }, uniquingKeysWith: { a, _ in a })
        let planner = Planner(
            // The store has no order; sort so lists and lookups behave the same after every load.
            tasks: decode(TaskItem.self, .task).map { var t = $0; t.rotation = rotations[t.id]; return t }
                .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) },
            occurrences: decode(TaskOccurrence.self, .occurrence)
                .sorted { ($0.scheduledDate, $0.id.uuidString) < ($1.scheduledDate, $1.id.uuidString) },
            events: decode(OccurrenceEvent.self, .event).sorted { $0.timestamp < $1.timestamp },
            habits: decode(Habit.self, .habit).sorted { $0.sortIndex < $1.sortIndex },
            habitCompletions: decode(HabitCompletion.self, .habitCompletion)
                .sorted { ($0.date, $0.slot, $0.id.uuidString) < ($1.date, $1.slot, $1.id.uuidString) })
        let extras = Dictionary(decode(GoalExtras.self, .goalExtras).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let settings = decode(NotificationSettings.self, .settings).first ?? NotificationSettings()
        let state = NemoState(planner: planner, household: household,
                              members: decode(HouseholdMember.self, .member).sorted {
                                  ($0.role == .owner ? 0 : 1, $0.displayName, $0.id.uuidString)
                                      < ($1.role == .owner ? 0 : 1, $1.displayName, $1.id.uuidString)
                              },
                              rooms: decode(Room.self, .room).sorted { $0.sortIndex < $1.sortIndex },
                              categories: decode(Category.self, .category)
                                  .sorted { ($0.sortIndex ?? .max, $0.name, $0.id.uuidString) < ($1.sortIndex ?? .max, $1.name, $1.id.uuidString) }
                                  .map { var c = $0; c.sortIndex = nil; return c },
                              notificationSettings: settings,
                              nudges: decode(FishNudge.self, .nudge).sorted { ($0.sentAt, $0.id.uuidString) < ($1.sentAt, $1.id.uuidString) },
                              shopping: decode(ShoppingItem.self, .shopping).sorted { ($0.addedAt, $0.id.uuidString) < ($1.addedAt, $1.id.uuidString) },
                              occasions: decode(Occasion.self, .occasion).sorted { ($0.month, $0.day, $0.name) < ($1.month, $1.day, $1.name) },
                              loyaltyCards: decode(LoyaltyCard.self, .loyaltyCard)
                                  .sorted { ($0.sortIndex, $0.addedAt, $0.id.uuidString) < ($1.sortIndex, $1.addedAt, $1.id.uuidString) },
                              goals: decode(Goal.self, .goal).map { extras[$0.id]?.applied(to: $0) ?? $0 }
                                  .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) },
                              checkups: decode(Checkup.self, .checkup).sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) },
                              checkupPersons: decode(CheckupPerson.self, .checkupPerson).sorted { ($0.name, $0.id.uuidString) < ($1.name, $1.id.uuidString) },
                              healthInfos: decode(HealthInfo.self, .healthInfo).sorted { $0.id.uuidString < $1.id.uuidString },
                              checkupRecipients: decode(CheckupRecipients.self, .checkupRecipients)
                                  .sorted { $0.id.uuidString < $1.id.uuidString },
                              togetherDates: decode(TogetherDate.self, .togetherDate).ordered,
                              cleanerTasks: decode(CleanerTask.self, .cleanerTask)
                                  .sorted { ($0.addedAt, $0.id.uuidString) < ($1.addedAt, $1.id.uuidString) },
                              goalReflections: decode(GoalReflection.self, .goalReflection)
                                  .sorted { ($0.start, $0.horizon.rawValue) < ($1.start, $1.horizon.rawValue) })
        return (state, skipped)
    }

    /// Records to write and delete so that `old` becomes `new`. Unchanged records are left alone,
    /// which keeps saves cheap and sync traffic small.
    public static func changes(from old: [StoredRecord], to new: [StoredRecord]) -> RecordChanges {
        let oldByKey = Dictionary(old.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        let newKeys = Set(new.map(\.key))
        let upserts = new.filter { oldByKey[$0.key] != $0 }
        // iCloud may bring a goal's extras (a chore's rotation) before the goal (chore) itself:
        // then they wait, not get deleted.
        func waits(_ record: StoredRecord) -> Bool {
            let owner: StoredRecord.Kind
            switch record.kind {
            case .goalExtras: owner = .goal
            case .choreRotation: owner = .task
            default: return false
            }
            return oldByKey["\(owner.rawValue)/\(record.id.uuidString)"] == nil
        }
        let deletions = old.filter { !newKeys.contains($0.key) && !waits($0) }
        return RecordChanges(upserts: upserts, deletions: deletions)
    }
}
