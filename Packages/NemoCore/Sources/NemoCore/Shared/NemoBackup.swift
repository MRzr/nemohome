import Foundation

/// A whole-app backup file: everything (habits, history, tasks, household, rooms…) in one JSON,
/// so data can move to another install, e.g. from a development build to TestFlight.
public struct NemoBackup: Codable, Sendable {
    public static let formatVersion = 1

    public var format: Int
    public var createdAt: Date
    public var appVersion: String?
    /// Who "me" was on the exporting device, so the import can pick the same person.
    public var meID: UUID?
    public var state: NemoState

    public init(state: NemoState, meID: UUID?, appVersion: String?, createdAt: Date = Date()) {
        self.format = Self.formatVersion
        self.createdAt = createdAt
        self.appVersion = appVersion
        self.meID = meID
        self.state = state
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    public enum ImportError: LocalizedError {
        case unreadable
        public var errorDescription: String? { "Soubor není záloha NEMO home." }
    }

    /// Reads a backup file; also accepts a bare saved state (the old nemo-state.json).
    public static func decode(_ data: Data) throws -> NemoBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let backup = try? decoder.decode(NemoBackup.self, from: data) { return backup }
        if let state = try? JSONDecoder().decode(NemoState.self, from: data) {
            return NemoBackup(state: state, meID: nil, appVersion: nil)
        }
        throw ImportError.unreadable
    }

    /// "NEMO-home-zaloha-2026-12-19.json"
    public static func fileName(on day: LocalDate) -> String { "NEMO-home-zaloha-\(day).json" }
}
