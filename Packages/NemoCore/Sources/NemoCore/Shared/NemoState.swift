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

    public init(planner: Planner, household: Household, members: [HouseholdMember], rooms: [Room],
                categories: [Category], notificationSettings: NotificationSettings) {
        self.planner = planner
        self.household = household
        self.members = members
        self.rooms = rooms
        self.categories = categories
        self.notificationSettings = notificationSettings
    }

    public var currentMember: HouseholdMember? { members.first(where: \.isCurrentUser) ?? members.first }
}

/// Where the state file lives.
public enum NemoStorage {
    /// Shared between the app and the widget extension (set in both targets' entitlements).
    public static let appGroup = "group.cz.nemohome.app"
    public static let fileName = "nemo-state.json"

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
