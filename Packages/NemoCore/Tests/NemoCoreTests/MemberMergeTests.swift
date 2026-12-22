import XCTest
@testable import NemoCore

final class MemberMergeTests: XCTestCase {
    let today = LocalDate(2026, 12, 22)
    let bara = HouseholdMember(displayName: "Bára", avatarEmoji: "🐠", colorHex: "#FF8800")
    // The kept Matěj has more history; the other one came from his old household.
    let matej = HouseholdMember(displayName: "Matěj", avatarEmoji: "🐳", colorHex: "#2288FF")
    let matej2 = HouseholdMember(displayName: "matěj ", avatarEmoji: "🦀", colorHex: "#22AA88")

    private func state() throws -> (NemoState, choreID: UUID) {
        var p = Planner()
        let room = UUID()
        let a = TaskItem(kind: .home, title: "Vysát", roomID: room, recurrence: ChoreInterval(1, .weeks).rule(from: today),
                         assigneeIDs: [matej2.id], isShared: true, createdBy: matej2.id)
        let b = TaskItem(kind: .home, title: "Koš", roomID: room, recurrence: ChoreInterval(1, .weeks).rule(from: today),
                         assigneeIDs: [matej.id, matej2.id], isShared: true, createdBy: matej.id)
        let c = TaskItem(kind: .home, title: "Okna", roomID: room, recurrence: ChoreInterval(1, .months).rule(from: today),
                         assigneeIDs: [matej.id], isShared: true, createdBy: matej.id)
        let occ = try XCTUnwrap(p.addTask(a, date: today, actor: matej2.id, today: today))
        p.addTask(b, date: today, actor: matej.id, today: today)
        p.addTask(c, date: today, actor: matej.id, today: today)
        for title in ["Prach", "Nádobí", "Prádlo"] {
            p.addTask(TaskItem(kind: .home, title: title, roomID: room, recurrence: ChoreInterval(1, .weeks).rule(from: today),
                               assigneeIDs: [matej.id], isShared: true, createdBy: matej.id),
                      date: today, actor: matej.id, today: today)
        }
        try p.complete(occ.id, on: today, by: matej2.id)
        var s = NemoState(planner: p, household: Household(name: "Doma", ownerMemberID: bara.id),
                          members: [bara, matej, matej2], rooms: [], categories: [],
                          notificationSettings: NotificationSettings())
        s.checkupRecipients = [CheckupRecipients(id: matej2.id, memberIDs: [matej2.id, bara.id])]
        return (s, a.id)
    }

    func testDuplicateMergedIntoMostUsedAndNothingLost() throws {
        var (s, choreID) = try state()
        let tasksBefore = s.planner.tasks.count, eventsBefore = s.planner.events.count
        XCTAssertTrue(s.mergeDuplicateMembers())

        XCTAssertEqual(s.members.filter { $0.status == .active }.map(\.id), [bara.id, matej.id])
        let dup = try XCTUnwrap(s.members.first { $0.id == matej2.id })
        XCTAssertEqual(dup.status, .removed)
        XCTAssertEqual(dup.mergedInto, matej.id)

        XCTAssertEqual(s.planner.tasks.count, tasksBefore)
        XCTAssertEqual(s.planner.events.count, eventsBefore)
        XCTAssertEqual(s.planner.task(choreID)?.assigneeIDs, [matej.id])
        XCTAssertEqual(s.planner.task(choreID)?.createdBy, matej.id)
        XCTAssertTrue(s.planner.tasks.allSatisfy { !$0.assigneeIDs.contains(matej2.id) })
        XCTAssertEqual(s.planner.tasks.first { $0.title == "Koš" }?.assigneeIDs, [matej.id])
        XCTAssertFalse(s.planner.occurrences.contains { $0.closedBy == matej2.id })
        XCTAssertFalse(s.planner.events.contains { $0.actorID == matej2.id })
        XCTAssertEqual(s.checkupRecipients.first?.id, matej.id)
        XCTAssertEqual(s.checkupRecipients.first?.memberIDs, [matej.id, bara.id])
        XCTAssertEqual(s.usedMembers(deviceMemberID: nil).map(\.displayName), ["Bára", "Matěj"])
    }

    func testRunningAgainChangesNothingAndLateReferencesMove() throws {
        var (s, choreID) = try state()
        s.mergeDuplicateMembers()
        XCTAssertFalse(s.mergeDuplicateMembers())
        // An iPhone that hadn't updated yet assigns the old profile again.
        let i = try XCTUnwrap(s.planner.tasks.firstIndex { $0.id == choreID })
        s.planner.tasks[i].assigneeIDs = [matej2.id]
        XCTAssertTrue(s.mergeDuplicateMembers())
        XCTAssertEqual(s.planner.task(choreID)?.assigneeIDs, [matej.id])
    }

    func testBothPhonesPickTheSameProfile() throws {
        var (s, _) = try state()
        var other = s
        other.members.reverse()
        s.mergeDuplicateMembers()
        other.mergeDuplicateMembers()
        XCTAssertEqual(s.memberMergeMap(), other.memberMergeMap())
    }

    func testDifferentNamesStay() throws {
        var s = NemoState(planner: Planner(), household: Household(name: "Doma", ownerMemberID: bara.id),
                          members: [bara, matej], rooms: [], categories: [], notificationSettings: NotificationSettings())
        XCTAssertFalse(s.mergeDuplicateMembers())
        XCTAssertTrue(s.memberMergeMap().isEmpty)
    }

    func testOldRecordsWithoutMergedIntoStillDecode() throws {
        let json = "{\"id\":\"\(UUID().uuidString)\",\"displayName\":\"Viki\",\"avatarEmoji\":\"👧\",\"colorHex\":\"#FFAA00\",\"role\":\"member\",\"status\":\"active\",\"isCurrentUser\":false}"
        let m = try JSONDecoder().decode(HouseholdMember.self, from: Data(json.utf8))
        XCTAssertNil(m.mergedInto)
    }
}
