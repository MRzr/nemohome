import Foundation

/// "I'm at the shop": set when the phone walks into a branch chosen at a loyalty card, cleared
/// when it walks out. The lock screen shopping widget shows the list only while this is active.
/// Kept per device in the App Group, so the widget can read it.
public struct ShopPresence: Codable, Equatable, Sendable {
    /// The shop's name, as the card is called ("Albert").
    public var shopName: String
    /// The watched place (card + branch), so leaving another shop doesn't clear this one.
    public var regionID: String
    public var enteredAt: Date

    /// A missed "left the shop" event must not keep the list on the lock screen all day.
    public static let maxStay: TimeInterval = 2 * 3600

    public init(shopName: String, regionID: String, enteredAt: Date) {
        self.shopName = shopName
        self.regionID = regionID
        self.enteredAt = enteredAt
    }

    public var expiresAt: Date { enteredAt.addingTimeInterval(Self.maxStay) }

    public func isActive(at now: Date) -> Bool {
        now >= enteredAt.addingTimeInterval(-60) && now < expiresAt
    }

    /// The widget's timeline: the list now (while at the shop), then nothing once the stay expires.
    public static func timeline(_ presence: ShopPresence?, now: Date) -> [(date: Date, shop: ShopPresence?)] {
        guard let presence, presence.isActive(at: now) else { return [(now, nil)] }
        return [(now, presence), (presence.expiresAt, nil)]
    }

    /// What's left after leaving `regionID`: another shop's presence stays.
    public static func leaving(_ regionID: String, current: ShopPresence?) -> ShopPresence? {
        current?.regionID == regionID ? nil : current
    }

    static let key = "shopPresence"

    /// Stored in the App Group (shared with the widgets).
    public static var current: ShopPresence? {
        get {
            let defaults = UserDefaults(suiteName: NemoStorage.appGroup) ?? .standard
            return defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(ShopPresence.self, from: $0) }
        }
        set {
            let defaults = UserDefaults(suiteName: NemoStorage.appGroup) ?? .standard
            defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
        }
    }
}
