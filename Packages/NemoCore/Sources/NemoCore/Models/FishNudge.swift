import Foundation

/// A little fish sent to someone else in the household: a smiling one ("dobrá práce", "mám tě rád")
/// or a frowning one ("ten koš pořád čeká…"). It travels with the shared household data and
/// shows up on the other iPhone as a notification.
public struct FishNudge: Identifiable, Codable, Hashable, Sendable {
    public enum Mood: String, Codable, CaseIterable, Sendable {
        case happy, grumpy

        public var emoji: String { self == .happy ? "😊" : "😠" }
        /// "usměvavou rybičku" / "zamračenou rybičku"
        public var czechAccusative: String { self == .happy ? "usměvavou rybičku" : "zamračenou rybičku" }
        public var czechName: String { self == .happy ? "Usměvavá rybička" : "Zamračená rybička" }
    }

    public var id: UUID
    public var from: UUID
    public var to: UUID
    public var mood: Mood
    public var sentAt: Date

    public init(id: UUID = UUID(), from: UUID, to: UUID, mood: Mood, sentAt: Date = Date()) {
        self.id = id
        self.from = from
        self.to = to
        self.mood = mood
        self.sentAt = sentAt
    }

    /// Fish older than this are cleaned up, so the shared data doesn't keep growing.
    public static let keepDays: Double = 14

    public func isFresh(now: Date = Date()) -> Bool { now.timeIntervalSince(sentAt) < Self.keepDays * 86_400 }
}
