import XCTest
import NemoCore
@testable import NEMO_home

/// Runs in Xcode (⌘U) against a throw-away SQLite file.
final class CoreDataStoreTests: XCTestCase {
    private var url: URL!

    override func setUp() {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("nemo-test-\(UUID()).sqlite")
    }

    override func tearDown() {
        let dir = url.deletingLastPathComponent()
        let shared = url.deletingPathExtension().lastPathComponent + "-shared.sqlite"
        for name in [url.lastPathComponent, shared] {
            for suffix in ["", "-shm", "-wal"] {
                try? FileManager.default.removeItem(at: dir.appendingPathComponent(name + suffix))
            }
        }
    }

    private func sampleState() -> NemoState {
        let s = SampleData.make(today: .today())
        return NemoState(planner: s.planner, household: s.household, members: s.members, rooms: s.rooms,
                         categories: s.categories, notificationSettings: NotificationSettings())
    }

    func testImportAndReloadKeepsEverything() throws {
        let store = try XCTUnwrap(CoreDataStore.open(at: url))
        let state = sampleState()
        let records = try RecordCodec.records(from: state)
        try store.replaceAll(with: records)

        // A second instance (like the widget) sees the same data.
        let other = try XCTUnwrap(CoreDataStore.open(at: url))
        let loaded = try other.loadRecords()
        XCTAssertEqual(Set(loaded), Set(records))
        let back = try XCTUnwrap(other.loadState())
        XCTAssertEqual(back.members, state.members)
        XCTAssertEqual(back.planner.habits.count, state.planner.habits.count)
    }

    func testChangesUpdateAndDelete() throws {
        let store = try XCTUnwrap(CoreDataStore.open(at: url))
        var state = sampleState()
        let before = try RecordCodec.records(from: state)
        try store.replaceAll(with: before)

        state.rooms.removeLast()
        state.household.name = "Náš domeček"
        let after = try RecordCodec.records(from: state)
        try store.apply(RecordCodec.changes(from: before, to: after))

        let loaded = try XCTUnwrap(store.loadState())
        XCTAssertEqual(loaded.household.name, "Náš domeček")
        XCTAssertEqual(loaded.rooms.count, state.rooms.count)
    }

    func testSharedAndPrivateRootsAreKept() throws {
        let store = try XCTUnwrap(CoreDataStore.open(at: url))
        let records = try RecordCodec.records(from: sampleState())
        try store.replaceAll(with: records)
        let loaded = try store.loadRecords()
        XCTAssertEqual(Set(loaded.filter(\.isShared).map(\.key)), Set(records.filter(\.isShared).map(\.key)))
    }

    /// A personal reminder that becomes shared moves to the household (one copy, not two).
    func testReminderChangingSidesIsWrittenOnce() throws {
        let store = try XCTUnwrap(CoreDataStore.open(at: url))
        var state = sampleState()
        let today = LocalDate.today()
        let reminder = TaskItem(kind: .reminder, title: "Dárek pro mámu")
        state.planner.addTask(reminder, date: nil, actor: nil, today: today)
        let before = try RecordCodec.records(from: state)
        try store.replaceAll(with: before)

        var task = try XCTUnwrap(state.planner.task(reminder.id))
        task.isShared = true
        try state.planner.updateTask(task, today: today, by: nil)
        let after = try RecordCodec.records(from: state)
        try store.apply(RecordCodec.changes(from: before, to: after))

        let loaded = try store.loadRecords()
        let copies = loaded.filter { $0.id == reminder.id && $0.kind == .task }
        XCTAssertEqual(copies.count, 1)
        XCTAssertEqual(copies.first?.isShared, true)
        XCTAssertFalse(store.hasJoinedHousehold)
    }
}
