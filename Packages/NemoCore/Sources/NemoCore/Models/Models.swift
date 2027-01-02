import Foundation

// Domain models. Plain value types: the UI and the business logic work with
// these, and the storage layer (Core Data + CloudKit, phase 3/4) maps to them.
// `TaskItem` is the spec's "Task" (Swift already has a `Task` type).

public struct UserProfile: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var displayName: String
    public var avatarEmoji: String
    public var colorHex: String
    public var timeZoneIdentifier: String

    public init(id: UUID = UUID(), displayName: String, avatarEmoji: String, colorHex: String,
                timeZoneIdentifier: String = TimeZone.current.identifier) {
        self.id = id
        self.displayName = displayName
        self.avatarEmoji = avatarEmoji
        self.colorHex = colorHex
        self.timeZoneIdentifier = timeZoneIdentifier
    }
}

public struct Household: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var ownerMemberID: UUID

    public init(id: UUID = UUID(), name: String, ownerMemberID: UUID) {
        self.id = id
        self.name = name
        self.ownerMemberID = ownerMemberID
    }
}

public struct HouseholdMember: Identifiable, Codable, Hashable, Sendable {
    public enum Role: String, Codable, Sendable { case owner, member }
    public enum Status: String, Codable, Sendable { case active, invited, removed }

    public var id: UUID
    public var displayName: String
    public var avatarEmoji: String
    public var colorHex: String
    public var role: Role
    public var status: Status
    /// Before 0.8: "the person using this device". Shared data can't know that, so it is only
    /// read once to migrate; the device keeps its own choice in `NemoStorage.deviceMemberID`.
    public var isCurrentUser: Bool
    /// 0.26.11: a duplicate profile merged into this one (same name). It stays stored as removed,
    /// so anything still pointing at it (an older app, an iPhone not synced yet) can be moved over.
    public var mergedInto: UUID?
    /// 0.33: how the app addresses the person ("Barboro"); nil = worked out from the name.
    public var salutation: String?
    /// 0.33: "female" / "male"; nil = guessed from the name (see `gender`).
    public var genderRaw: String?

    public init(id: UUID = UUID(), displayName: String, avatarEmoji: String, colorHex: String,
                role: Role = .member, status: Status = .active, isCurrentUser: Bool = false, mergedInto: UUID? = nil) {
        self.id = id
        self.displayName = displayName
        self.avatarEmoji = avatarEmoji
        self.colorHex = colorHex
        self.role = role
        self.status = status
        self.isCurrentUser = isCurrentUser
        self.mergedInto = mergedInto
    }
}

public struct Room: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var symbolName: String
    public var colorHex: String
    public var sortIndex: Int
    /// A seasonal challenge's temporary room ("christmas-2026"); nil for ordinary rooms.
    public var challengeKey: String?
    /// The challenge's big day; the room goes away after it.
    public var endsOn: LocalDate?

    public init(id: UUID = UUID(), name: String, symbolName: String, colorHex: String, sortIndex: Int,
                challengeKey: String? = nil, endsOn: LocalDate? = nil) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.colorHex = colorHex
        self.sortIndex = sortIndex
        self.challengeKey = challengeKey
        self.endsOn = endsOn
    }

    public var isChallenge: Bool { challengeKey != nil }
    /// The challenge id without the year ("christmas").
    public var challengeID: String? { challengeKey.map { String($0.split(separator: "-").first ?? "") } }
    public func isActiveChallenge(on today: LocalDate) -> Bool {
        guard isChallenge, let endsOn else { return false }
        return !(endsOn < today)
    }

    /// Rooms offered when a household is created.
    public static func presets() -> [Room] {
        let items: [(String, String, String)] = [
            ("Kuchyně", "fork.knife", "#F2A65A"),
            ("Obývací pokoj", "sofa", "#7FB7BE"),
            ("Ložnice", "bed.double", "#A78BDA"),
            ("Dětský pokoj", "teddybear", "#F28DB2"),
            ("Koupelna", "shower", "#5DA9E9"),
            ("Toaleta", "toilet", "#8FC1E3"),
            ("Chodba", "door.left.hand.open", "#B5A48B"),
            ("Pracovna", "desktopcomputer", "#6C8EAD"),
            ("Technická místnost", "wrench.and.screwdriver", "#8D99AE"),
            ("Zahrada", "leaf", "#7BC67E"),
            ("Garáž", "car", "#9AA5B1"),
        ]
        return items.enumerated().map { i, item in
            Room(name: item.0, symbolName: item.1, colorHex: item.2, sortIndex: i)
        }
    }
}

public struct Category: Identifiable, Codable, Hashable, Sendable {
    public enum Scope: String, Codable, Sendable { case habit, task, home }
    public var id: UUID
    public var name: String
    public var colorHex: String
    public var symbolName: String
    public var scope: Scope
    /// Position in the list, written only into the stored record (the database keeps no order).
    /// In memory the order is the array order and this stays nil.
    var sortIndex: Int?

    public init(id: UUID = UUID(), name: String, colorHex: String, symbolName: String, scope: Scope) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.symbolName = symbolName
        self.scope = scope
    }
}

public enum Priority: Int, Codable, CaseIterable, Comparable, Sendable {
    case none = 0, low, medium, high

    public static func < (lhs: Priority, rhs: Priority) -> Bool { lhs.rawValue < rhs.rawValue }

    public var czech: String {
        switch self {
        case .none: return "Žádná"
        case .low: return "Nízká"
        case .medium: return "Střední"
        case .high: return "Vysoká"
        }
    }
}

public struct TimeOfDay: Codable, Hashable, Comparable, Sendable {
    public var hour: Int
    public var minute: Int
    public init(_ hour: Int, _ minute: Int) {
        self.hour = hour
        self.minute = minute
    }
    public static func < (lhs: TimeOfDay, rhs: TimeOfDay) -> Bool {
        (lhs.hour, lhs.minute) < (rhs.hour, rhs.minute)
    }
    public var formatted: String { String(format: "%d:%02d", hour, minute) }
    /// "v 9:00", but "ve 14:00" (ve dvě, ve tři, ve čtyři, ve dvanáct, ve dvacet…).
    public var czechAt: String { ([2, 3, 4, 12, 13, 14, 20, 21, 22, 23].contains(hour) ? "ve " : "v ") + formatted }
}

/// Definition of a one-off reminder or a household chore.
public struct TaskItem: Identifiable, Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case reminder
        case home
    }

    public var id: UUID
    public var kind: Kind
    public var title: String
    public var notes: String
    public var priority: Priority
    public var categoryID: UUID?
    public var roomID: UUID?
    /// Optional time of day; nil = any time that day.
    public var dueTime: TimeOfDay?
    /// Reminder offsets in minutes before `dueTime` (0 = at the time). Several are allowed.
    public var reminderOffsets: [Int]
    /// nil = one-off task.
    public var recurrence: RecurrenceRule?
    /// Who is responsible. Empty = anyone in the household.
    public var assigneeIDs: [UUID]
    /// 0.35: the assignees take turns (nil = they share it). Stored in a record of its own, see `StoredRotation`.
    public var rotation: ChoreRotation?
    public var isShared: Bool
    public var createdAt: Date
    public var createdBy: UUID?
    public var deletedAt: Date?

    public init(id: UUID = UUID(), kind: Kind, title: String, notes: String = "", priority: Priority = .none,
                categoryID: UUID? = nil, roomID: UUID? = nil, dueTime: TimeOfDay? = nil,
                reminderOffsets: [Int] = [], recurrence: RecurrenceRule? = nil, assigneeIDs: [UUID] = [],
                rotation: ChoreRotation? = nil, isShared: Bool = false, createdAt: Date = Date(), createdBy: UUID? = nil, deletedAt: Date? = nil) {
        self.id = id
        self.kind = kind
        self.title = title
        self.notes = notes
        self.priority = priority
        self.categoryID = categoryID
        self.roomID = roomID
        self.dueTime = dueTime
        self.reminderOffsets = reminderOffsets
        self.recurrence = recurrence
        self.assigneeIDs = assigneeIDs
        self.rotation = rotation
        self.isShared = isShared
        self.createdAt = createdAt
        self.createdBy = createdBy
        self.deletedAt = deletedAt
    }

    public var isRecurring: Bool { recurrence != nil }
    public var isDeleted: Bool { deletedAt != nil }

    public func isAssigned(to memberID: UUID) -> Bool { assigneeIDs.contains(memberID) }

    // Decoding also accepts files saved by version 0.2 (single `assigneeID`).
    enum CodingKeys: String, CodingKey {
        case id, kind, title, notes, priority, categoryID, roomID, dueTime, reminderOffsets, recurrence
        case assigneeIDs, assigneeID, rotation, isShared, createdAt, createdBy, deletedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        kind = try c.decode(Kind.self, forKey: .kind)
        title = try c.decode(String.self, forKey: .title)
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        priority = try c.decodeIfPresent(Priority.self, forKey: .priority) ?? .none
        categoryID = try c.decodeIfPresent(UUID.self, forKey: .categoryID)
        roomID = try c.decodeIfPresent(UUID.self, forKey: .roomID)
        dueTime = try c.decodeIfPresent(TimeOfDay.self, forKey: .dueTime)
        reminderOffsets = try c.decodeIfPresent([Int].self, forKey: .reminderOffsets) ?? []
        recurrence = try c.decodeIfPresent(RecurrenceRule.self, forKey: .recurrence)
        if let ids = try c.decodeIfPresent([UUID].self, forKey: .assigneeIDs) {
            assigneeIDs = ids
        } else {
            assigneeIDs = (try c.decodeIfPresent(UUID.self, forKey: .assigneeID)).map { [$0] } ?? []
        }
        rotation = try c.decodeIfPresent(ChoreRotation.self, forKey: .rotation)
        isShared = try c.decodeIfPresent(Bool.self, forKey: .isShared) ?? false
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        createdBy = try c.decodeIfPresent(UUID.self, forKey: .createdBy)
        deletedAt = try c.decodeIfPresent(Date.self, forKey: .deletedAt)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(kind, forKey: .kind)
        try c.encode(title, forKey: .title)
        try c.encode(notes, forKey: .notes)
        try c.encode(priority, forKey: .priority)
        try c.encodeIfPresent(categoryID, forKey: .categoryID)
        try c.encodeIfPresent(roomID, forKey: .roomID)
        try c.encodeIfPresent(dueTime, forKey: .dueTime)
        try c.encode(reminderOffsets, forKey: .reminderOffsets)
        try c.encodeIfPresent(recurrence, forKey: .recurrence)
        try c.encode(assigneeIDs, forKey: .assigneeIDs)
        try c.encodeIfPresent(rotation, forKey: .rotation)
        try c.encode(isShared, forKey: .isShared)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encodeIfPresent(createdBy, forKey: .createdBy)
        try c.encodeIfPresent(deletedAt, forKey: .deletedAt)
    }
}

public enum OccurrenceStatus: String, Codable, Sendable, CaseIterable {
    case scheduled
    case done
    case skipped

    public var czech: String {
        switch self {
        case .scheduled: return "Naplánováno"
        case .done: return "Splněno"
        case .skipped: return "Přeskočeno"
        }
    }
}

/// One concrete instance of a task on one day. History lives here, independent of the rule.
public struct TaskOccurrence: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var taskID: UUID
    /// The day the plan put it on. Never changes after creation.
    public var scheduledDate: LocalDate
    /// The day it is shown on now (differs after postponing).
    public var effectiveDate: LocalDate
    public var status: OccurrenceStatus
    public var closedAt: Date?
    public var closedBy: UUID?
    public var postponeCount: Int
    public var note: String
    /// Title at the time the occurrence was created, so history stays readable after edits.
    public var titleSnapshot: String
    /// Local edits that apply to this occurrence only ("change just this one").
    public var overrideTitle: String?
    public var overrideTime: TimeOfDay?
    /// A personal reminder with no date ("just remember it"). It is never overdue;
    /// `effectiveDate` holds the day it was created, and later the day it was done.
    public var isUndated: Bool

    public init(id: UUID, taskID: UUID, scheduledDate: LocalDate, effectiveDate: LocalDate? = nil,
                status: OccurrenceStatus = .scheduled, closedAt: Date? = nil, closedBy: UUID? = nil,
                postponeCount: Int = 0, note: String = "", titleSnapshot: String,
                overrideTitle: String? = nil, overrideTime: TimeOfDay? = nil, isUndated: Bool = false) {
        self.id = id
        self.taskID = taskID
        self.scheduledDate = scheduledDate
        self.effectiveDate = effectiveDate ?? scheduledDate
        self.status = status
        self.closedAt = closedAt
        self.closedBy = closedBy
        self.postponeCount = postponeCount
        self.note = note
        self.titleSnapshot = titleSnapshot
        self.overrideTitle = overrideTitle
        self.overrideTime = overrideTime
        self.isUndated = isUndated
    }

    public var isOpen: Bool { status == .scheduled }
    public var wasPostponed: Bool { postponeCount > 0 }

    public func isOverdue(today: LocalDate) -> Bool { isOpen && !isUndated && effectiveDate < today }

    enum CodingKeys: String, CodingKey {
        case id, taskID, scheduledDate, effectiveDate, status, closedAt, closedBy, postponeCount, note
        case titleSnapshot, overrideTitle, overrideTime, isUndated
    }

    // Accepts files saved before `isUndated` existed.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        taskID = try c.decode(UUID.self, forKey: .taskID)
        scheduledDate = try c.decode(LocalDate.self, forKey: .scheduledDate)
        effectiveDate = try c.decode(LocalDate.self, forKey: .effectiveDate)
        status = try c.decode(OccurrenceStatus.self, forKey: .status)
        closedAt = try c.decodeIfPresent(Date.self, forKey: .closedAt)
        closedBy = try c.decodeIfPresent(UUID.self, forKey: .closedBy)
        postponeCount = try c.decodeIfPresent(Int.self, forKey: .postponeCount) ?? 0
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        titleSnapshot = try c.decodeIfPresent(String.self, forKey: .titleSnapshot) ?? ""
        overrideTitle = try c.decodeIfPresent(String.self, forKey: .overrideTitle)
        overrideTime = try c.decodeIfPresent(TimeOfDay.self, forKey: .overrideTime)
        isUndated = try c.decodeIfPresent(Bool.self, forKey: .isUndated) ?? false
    }
}

/// Append-only history of what happened to an occurrence (who, what, when).
public struct OccurrenceEvent: Identifiable, Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case created, completed, skipped, postponed, reopened, edited, assigned
    }
    public var id: UUID
    public var occurrenceID: UUID
    public var taskID: UUID
    public var kind: Kind
    public var fromDate: LocalDate?
    public var toDate: LocalDate?
    public var actorID: UUID?
    public var timestamp: Date

    public init(id: UUID = UUID(), occurrenceID: UUID, taskID: UUID, kind: Kind, fromDate: LocalDate? = nil,
                toDate: LocalDate? = nil, actorID: UUID?, timestamp: Date) {
        self.id = id
        self.occurrenceID = occurrenceID
        self.taskID = taskID
        self.kind = kind
        self.fromDate = fromDate
        self.toDate = toDate
        self.actorID = actorID
        self.timestamp = timestamp
    }
}

public struct Habit: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var details: String
    public var emoji: String
    public var colorHex: String
    public var categoryID: UUID?
    public var recurrence: RecurrenceRule
    /// How many check-ins per scheduled day (2 = morning and evening).
    public var timesPerDay: Int
    /// Morning or evening (nil in data from before 0.4 = morning, or both when `timesPerDay` is 2).
    public var partOfDay: PartOfDay?
    public var reminderTimes: [TimeOfDay]
    public var goal: String
    public var pausedRanges: [ClosedRange<LocalDate>]
    public var isArchived: Bool
    public var sortIndex: Int
    /// Rules that applied before the series was moved ("Na zítra"), each ending the day before
    /// the next one starts. Keeps the history judged by the timetable it had back then.
    public var earlierRules: [RecurrenceRule]?

    /// The rule that applies on `day`.
    public func rule(on day: LocalDate) -> RecurrenceRule {
        if day >= recurrence.startDate { return recurrence }
        return earlierRules?.last { $0.startDate <= day && ($0.endDate.map { day <= $0 } ?? true) } ?? recurrence
    }

    /// When the habit started (the first rule's start).
    public var firstStartDate: LocalDate { earlierRules?.first?.startDate ?? recurrence.startDate }

    public init(id: UUID = UUID(), name: String, details: String = "", emoji: String, colorHex: String,
                categoryID: UUID? = nil, recurrence: RecurrenceRule, timesPerDay: Int = 1,
                reminderTimes: [TimeOfDay] = [], goal: String = "", pausedRanges: [ClosedRange<LocalDate>] = [],
                isArchived: Bool = false, sortIndex: Int = 0) {
        self.id = id
        self.name = name
        self.details = details
        self.emoji = emoji
        self.colorHex = colorHex
        self.categoryID = categoryID
        self.recurrence = recurrence
        self.timesPerDay = timesPerDay
        self.reminderTimes = reminderTimes
        self.goal = goal
        self.pausedRanges = pausedRanges
        self.isArchived = isArchived
        self.sortIndex = sortIndex
    }

    public enum PartOfDay: String, Codable, CaseIterable, Hashable, Sendable {
        case morning, evening, both

        public var czech: String {
            switch self {
            case .morning: "Ráno"
            case .evening: "Večer"
            case .both: "Ráno i večer"
            }
        }
    }

    /// When in the day the habit belongs.
    public var timing: PartOfDay {
        get { timesPerDay >= 2 ? .both : (partOfDay == .evening ? .evening : .morning) }
        set {
            partOfDay = newValue
            timesPerDay = newValue == .both ? 2 : 1
        }
    }

    public func isPaused(on day: LocalDate) -> Bool {
        pausedRanges.contains { $0.contains(day) }
    }

    /// Paused from `since` with no end yet.
    public var isPausedNow: Bool {
        pausedRanges.contains { $0.upperBound == .distantFuture }
    }
}

extension LocalDate {
    /// Open end for a pause that hasn't ended.
    public static let distantFuture = LocalDate(9999, 12, 31)
}

public enum HabitCheckStatus: String, Codable, Sendable {
    case done, skipped, missed
}

public struct HabitCompletion: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var habitID: UUID
    public var date: LocalDate
    /// 0 for single check-in habits, 0/1 for morning/evening.
    public var slot: Int
    public var status: HabitCheckStatus
    public var note: String
    public var recordedAt: Date

    public init(id: UUID = UUID(), habitID: UUID, date: LocalDate, slot: Int = 0, status: HabitCheckStatus,
                note: String = "", recordedAt: Date = Date()) {
        self.id = id
        self.habitID = habitID
        self.date = date
        self.slot = slot
        self.status = status
        self.note = note
        self.recordedAt = recordedAt
    }
}

public struct NotificationSettings: Codable, Hashable, Sendable {
    public var morningSummaryEnabled: Bool
    public var morningSummaryTime: TimeOfDay
    /// Reminders with a time of day ring at that time.
    public var taskReminders: Bool
    /// Not used since 0.33 (nothing is ever overdue); kept so older versions can read the settings.
    public var upcomingDeadlines: Bool
    public var overdue: Bool
    public var habitReminders: Bool
    public var assignments: Bool
    public var sharedChanges: Bool
    public var quietHoursStart: TimeOfDay
    public var quietHoursEnd: TimeOfDay
    public var maxPerDay: Int
    /// "Režim dovolená" of this person (no reminders on those days).
    public var vacation: Vacation?
    /// What the morning summary contains (nil = defaults, see `morning`).
    public var morningContent: MorningContent?
    /// Quiet note when someone else adds to the shopping list (nil = on).
    public var shoppingAddsSetting: Bool?
    public var shoppingAdds: Bool {
        get { shoppingAddsSetting ?? true }
        set { shoppingAddsSetting = newValue }
    }

    /// When the evening habits reminder comes (nil = 20:00).
    public var eveningHabitTimeSetting: TimeOfDay?
    public var eveningHabitTime: TimeOfDay {
        get { eveningHabitTimeSetting ?? NotificationPlanner.defaultEveningHabitTime }
        set { eveningHabitTimeSetting = newValue }
    }

    public init(morningSummaryEnabled: Bool = true, morningSummaryTime: TimeOfDay = .init(7, 0),
                taskReminders: Bool = true, upcomingDeadlines: Bool = true, overdue: Bool = true,
                habitReminders: Bool = true, assignments: Bool = true, sharedChanges: Bool = false,
                quietHoursStart: TimeOfDay = .init(22, 0), quietHoursEnd: TimeOfDay = .init(7, 0),
                maxPerDay: Int = 10) {
        self.morningSummaryEnabled = morningSummaryEnabled
        self.morningSummaryTime = morningSummaryTime
        self.taskReminders = taskReminders
        self.upcomingDeadlines = upcomingDeadlines
        self.overdue = overdue
        self.habitReminders = habitReminders
        self.assignments = assignments
        self.sharedChanges = sharedChanges
        self.quietHoursStart = quietHoursStart
        self.quietHoursEnd = quietHoursEnd
        self.maxPerDay = maxPerDay
    }
}
