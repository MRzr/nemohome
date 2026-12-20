import XCTest
@testable import NemoCore

final class SeasonalChallengeJoinTests: XCTestCase {
    func testOnlyAcceptersGetTheChores() throws {
        let bara = UUID(), matej = UUID()
        let today = LocalDate(2026, 12, 20)
        let room = Room(name: "Vánoce", symbolName: "tree", colorHex: "#C62828", sortIndex: -1,
                        challengeKey: "christmas-2026", endsOn: LocalDate(2026, 12, 24))
        var planner = Planner()
        // An old chore with nobody assigned (accepted by Bára) and a new one assigned to her.
        var old = TaskItem(kind: .home, title: "Stromeček", roomID: room.id, isShared: true)
        old.createdBy = bara
        _ = planner.addTask(old, date: today, lastDone: nil, actor: bara, today: today)
        var new = TaskItem(kind: .home, title: "Cukroví", roomID: room.id, assigneeIDs: [bara], isShared: true)
        new.createdBy = bara
        _ = planner.addTask(new, date: today, lastDone: nil, actor: bara, today: today)

        XCTAssertEqual(SeasonalChallenge.participants(of: room, planner: planner), [bara])

        try SeasonalChallenge.join(room, member: matej, planner: &planner, today: today)
        XCTAssertEqual(SeasonalChallenge.participants(of: room, planner: planner), [bara, matej])
        for task in planner.tasks { XCTAssertEqual(Set(task.assigneeIDs), [bara, matej]) }
    }
}
