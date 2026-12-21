import Foundation

/// A backup of the whole household, made automatically once a day on each iPhone and kept for
/// two weeks, so everything can go back to how it was on a given day if something gets lost again.
/// Stored only on this iPhone (not in iCloud), so a sync mistake can't reach them.
public struct DailyBackups: Sendable {
    public static let keepDays = 14
    static let prefix = "nemo-day-"

    public let directory: URL

    public init(directory: URL) { self.directory = directory }

    /// The app's own folder (Application Support/Zalohy).
    public static var standard: DailyBackups {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return DailyBackups(directory: base.appendingPathComponent("Zalohy", isDirectory: true))
    }

    public static func fileName(for day: LocalDate) -> String { "\(prefix)\(day).json" }

    static func day(fromFileName name: String) -> LocalDate? {
        guard name.hasPrefix(prefix), name.hasSuffix(".json") else { return nil }
        let parts = name.dropFirst(prefix.count).dropLast(5).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        let day = LocalDate(parts[0], parts[1], parts[2])
        return day.day == parts[2] ? day : nil
    }

    /// Days with a backup, newest first.
    public func days() -> [LocalDate] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        return names.compactMap(Self.day(fromFileName:)).sorted(by: >)
    }

    public func hasBackup(on day: LocalDate) -> Bool { days().contains(day) }

    /// Writes today's backup (once a day; an empty household is never saved over a real one)
    /// and removes those older than `keepDays`. Returns true when a file was written.
    @discardableResult
    public func saveIfNeeded(_ backup: NemoBackup, today: LocalDate) throws -> Bool {
        guard !hasBackup(on: today), Self.isWorthKeeping(backup.state) else { return false }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try backup.encoded().write(to: directory.appendingPathComponent(Self.fileName(for: today)), options: .atomic)
        prune(today: today)
        return true
    }

    public func load(_ day: LocalDate) throws -> NemoBackup {
        try NemoBackup.decode(Data(contentsOf: directory.appendingPathComponent(Self.fileName(for: day))))
    }

    public func prune(today: LocalDate) {
        let oldest = today.adding(days: -(Self.keepDays - 1))
        for day in days() where day < oldest {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(Self.fileName(for: day)))
        }
    }

    /// A household still arriving from iCloud (no members, nothing in it) isn't backed up.
    public static func isWorthKeeping(_ state: NemoState) -> Bool {
        !state.members.isEmpty && !(state.planner.tasks.isEmpty && state.planner.habits.isEmpty)
    }
}
