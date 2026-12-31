import Foundation

/// One thing for the cleaner to do ("Umýt okna"). Shared with the household, but on its own:
/// never a chore, so it has no room, date or person and never counts in statistics or the aquarium.
public struct CleanerTask: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var addedAt: Date
    /// Set when it's ticked off; it can go back on the list for the next cleaning.
    public var doneAt: Date?

    public var isDone: Bool { doneAt != nil }

    public init(id: UUID = UUID(), title: String, addedAt: Date = Date(), doneAt: Date? = nil) {
        self.id = id
        self.title = title
        self.addedAt = addedAt
        self.doneAt = doneAt
    }
}

public extension [CleanerTask] {
    /// Still to do, in the order they were added.
    var open: [CleanerTask] { filter { !$0.isDone } }
    /// Ticked off, the latest first.
    var done: [CleanerTask] {
        filter(\.isDone).sorted { ($0.doneAt ?? .distantPast) > ($1.doneAt ?? .distantPast) }
    }

    /// What gets copied: "• Umýt okna", one open task per line.
    var copyText: String { open.map { "• " + $0.title }.joined(separator: "\n") }

    /// Adds a task. The same one already on the list isn't added twice; a ticked-off one comes back.
    mutating func add(_ text: String, at now: Date = Date()) {
        let title = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        if let i = firstIndex(where: { $0.title.lowercased() == title.lowercased() }) {
            if self[i].isDone { putBack(self[i].id, at: now) }
            return
        }
        append(CleanerTask(title: title, addedAt: now))
    }

    /// Back on the list, at its end.
    mutating func putBack(_ id: UUID, at now: Date = Date()) {
        guard let i = firstIndex(where: { $0.id == id }) else { return }
        var task = remove(at: i)
        task.doneAt = nil
        task.addedAt = now
        append(task)
    }

    mutating func markDone(_ id: UUID, at now: Date = Date()) {
        guard let i = firstIndex(where: { $0.id == id }) else { return }
        self[i].doneAt = now
    }

    /// Takes the open tasks off the list (they were just copied); ticked-off ones stay.
    mutating func removeOpen() -> [CleanerTask] {
        let removed = open
        removeAll { !$0.isDone }
        return removed
    }

    /// Undo of `removeOpen`: back in their old order, next to anything added since.
    mutating func restore(_ tasks: [CleanerTask]) {
        let known = Set(map(\.id))
        self = (self + tasks.filter { !known.contains($0.id) }).sorted { $0.addedAt < $1.addedAt }
    }

    mutating func markAllDone(at now: Date = Date()) {
        for i in indices where !self[i].isDone { self[i].doneAt = now }
    }
}
