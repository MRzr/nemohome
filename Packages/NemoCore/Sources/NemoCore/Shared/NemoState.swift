import Foundation

/// Everything the app stores, in one Codable value. The app and its widgets read and
/// write the same file in the shared App Group container.
public struct NemoState: Codable, Sendable {
    public var planner: Planner
    public var household: Household
    public var members: [HouseholdMember]
    public var rooms: [Room]
    public var categories: [Category]
    public var notificationSettings: NotificationSettings
    /// Fish sent between household members (shared with the household).
    public var nudges: [FishNudge]
    /// The shared shopping list and everything bought before.
    public var shopping: [ShoppingItem]
    /// Birthdays, name days and anniversaries (shared with the household).
    public var occasions: [Occasion]
    /// Store loyalty cards kept with the shopping list (shared with the household).
    public var loyaltyCards: [LoyaltyCard]
    /// Resolutions and long-term goals (shared ones with the household, the rest private).
    public var goals: [Goal]
    /// Preventive check-ups (shared with the household).
    public var checkups: [Checkup]
    /// People with check-ups who aren't household members, like a child (shared).
    public var checkupPersons: [CheckupPerson]
    /// Important health details per person (private: never shared with the household).
    public var healthInfos: [HealthInfo]
    /// Who gets each person's check-up reminders (shared).
    public var checkupRecipients: [CheckupRecipients]
    /// The days the couple counts from: relationship, wedding (shared).
    public var togetherDates: [TogetherDate]
    /// The separate list for the cleaner (shared).
    public var cleanerTasks: [CleanerTask]
    /// What to take on from each month's or year's look back at the goals (private).
    public var goalReflections: [GoalReflection]

    public init(planner: Planner, household: Household, members: [HouseholdMember], rooms: [Room],
                categories: [Category], notificationSettings: NotificationSettings, nudges: [FishNudge] = [],
                shopping: [ShoppingItem] = [], occasions: [Occasion] = [],
                loyaltyCards: [LoyaltyCard] = [], goals: [Goal] = [], checkups: [Checkup] = [],
                checkupPersons: [CheckupPerson] = [], healthInfos: [HealthInfo] = [],
                checkupRecipients: [CheckupRecipients] = [], togetherDates: [TogetherDate] = [],
                cleanerTasks: [CleanerTask] = [], goalReflections: [GoalReflection] = []) {
        self.planner = planner
        self.household = household
        self.members = members
        self.rooms = rooms
        self.categories = categories
        self.notificationSettings = notificationSettings
        self.nudges = nudges
        self.shopping = shopping
        self.occasions = occasions
        self.loyaltyCards = loyaltyCards
        self.goals = goals
        self.checkups = checkups
        self.checkupPersons = checkupPersons
        self.healthInfos = healthInfos
        self.checkupRecipients = checkupRecipients
        self.togetherDates = togetherDates
        self.cleanerTasks = cleanerTasks
        self.goalReflections = goalReflections
    }

    private enum CodingKeys: String, CodingKey {
        case planner, household, members, rooms, categories, notificationSettings, nudges, shopping, occasions, loyaltyCards, goals
        case checkups, checkupPersons, healthInfos, checkupRecipients, togetherDates, cleanerTasks, goalReflections
    }

    // Files and backups from before 0.12.1 have no fish.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        planner = try c.decode(Planner.self, forKey: .planner)
        household = try c.decode(Household.self, forKey: .household)
        members = try c.decode([HouseholdMember].self, forKey: .members)
        rooms = try c.decode([Room].self, forKey: .rooms)
        categories = try c.decode([Category].self, forKey: .categories)
        notificationSettings = try c.decode(NotificationSettings.self, forKey: .notificationSettings)
        nudges = try c.decodeIfPresent([FishNudge].self, forKey: .nudges) ?? []
        shopping = try c.decodeIfPresent([ShoppingItem].self, forKey: .shopping) ?? []
        occasions = try c.decodeIfPresent([Occasion].self, forKey: .occasions) ?? []
        loyaltyCards = try c.decodeIfPresent([LoyaltyCard].self, forKey: .loyaltyCards) ?? []
        goals = try c.decodeIfPresent([Goal].self, forKey: .goals) ?? []
        checkups = try c.decodeIfPresent([Checkup].self, forKey: .checkups) ?? []
        checkupPersons = try c.decodeIfPresent([CheckupPerson].self, forKey: .checkupPersons) ?? []
        healthInfos = try c.decodeIfPresent([HealthInfo].self, forKey: .healthInfos) ?? []
        checkupRecipients = try c.decodeIfPresent([CheckupRecipients].self, forKey: .checkupRecipients) ?? []
        togetherDates = try c.decodeIfPresent([TogetherDate].self, forKey: .togetherDates) ?? []
        cleanerTasks = try c.decodeIfPresent([CleanerTask].self, forKey: .cleanerTasks) ?? []
        goalReflections = try c.decodeIfPresent([GoalReflection].self, forKey: .goalReflections) ?? []
    }

    /// The person using this device (chosen per device, see `NemoStorage.deviceMemberID`).
    public var currentMember: HouseholdMember? { member(forDevice: NemoStorage.deviceMemberID) }

    /// The member this device belongs to: the one chosen on this device, else the pre-0.8
    /// `isCurrentUser` flag, else the first member.
    public func member(forDevice id: UUID?) -> HouseholdMember? {
        if let id, let chosen = members.first(where: { $0.id == id }) { return chosen }
        return members.first(where: \.isCurrentUser) ?? members.first
    }

    /// True when this device has a member chosen and it belongs to this household.
    public func knowsDeviceMember(_ id: UUID?) -> Bool {
        guard let id else { return false }
        return members.contains { $0.id == id && $0.status != .removed }
    }
}

/// Where the state file lives.
public enum NemoStorage {
    /// Shared between the app and the widget extension (set in both targets' entitlements).
    public static let appGroup = "group.cz.nemohome.app"
    public static let fileName = "nemo-state.json"
    static let deviceMemberKey = "currentMemberID"

    /// Who uses this device. Kept per device (not in the shared household data), so Barbora's
    /// and Matěj's iPhones each know who "já" is. Shared with the widgets via the App Group.
    public static var deviceMemberID: UUID? {
        get { (UserDefaults(suiteName: appGroup) ?? .standard).string(forKey: deviceMemberKey).flatMap(UUID.init) }
        set { (UserDefaults(suiteName: appGroup) ?? .standard).set(newValue?.uuidString, forKey: deviceMemberKey) }
    }

    /// The shared file, or the app's own Application Support when the App Group isn't available
    /// (for example before the capability is enabled in the developer account).
    public static func stateURL() -> URL {
        let fm = FileManager.default
        #if canImport(Darwin)
        if let group = fm.containerURL(forSecurityApplicationGroupIdentifier: appGroup) {
            return group.appendingPathComponent(fileName)
        }
        #endif
        let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(fileName)
    }

    /// False when the App Group capability is missing from the signed app or widget,
    /// in which case the two can't see each other's data.
    public static var isSharedContainerAvailable: Bool {
        #if canImport(Darwin)
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) != nil
        #else
        return false
        #endif
    }

    /// The pre-0.4 location (app-only). Moved to the shared container once.
    public static func legacyURL() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(fileName)
    }

    public static func load(from url: URL = stateURL()) -> NemoState? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(NemoState.self, from: data)
    }

    public static func save(_ state: NemoState, to url: URL = stateURL()) throws {
        let data = try JSONEncoder().encode(state)
        try data.write(to: url, options: .atomic)
    }
}
