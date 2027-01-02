import XCTest
@testable import NemoCore

final class CheckupTests: XCTestCase {
    let viki = UUID()
    let matej = UUID()
    let bara = UUID()

    func names(_ id: UUID) -> String? { id == viki ? "Viki" : id == matej ? "Matěj" : nil }
    var recipients: [CheckupRecipients] = []
    func assignees(_ id: UUID) -> [UUID] { CheckupRecipients.members(for: id, in: recipients, active: [matej, bara]) }

    func hygiene(last: LocalDate = LocalDate(2026, 3, 15), months: Int = 6) -> Checkup {
        Checkup(personID: viki, doctor: "Dentální hygiena", title: "Dentální hygiena", lastDate: last, intervalMonths: months)
    }

    func emptyPlanner() -> Planner { Planner(tasks: [], occurrences: [], events: [], habits: [], habitCompletions: []) }

    // MARK: - Dates

    func testNextDateAndReminderDate() {
        let c = hygiene()
        XCTAssertEqual(c.nextDate, LocalDate(2026, 9, 1))
        XCTAssertEqual(c.reminderDate, LocalDate(2026, 8, 1))
    }

    func testMonthPrecision() {
        XCTAssertEqual(hygiene(last: LocalDate(2026, 8, 31), months: 6).nextDate, LocalDate(2027, 2, 1))
        XCTAssertEqual(hygiene(last: LocalDate(2028, 2, 29), months: 12).nextDate, LocalDate(2029, 2, 1))
        XCTAssertEqual(hygiene(last: LocalDate(2025, 10, 1), months: 18).nextDate, LocalDate(2027, 4, 1))
        XCTAssertEqual(hygiene(last: LocalDate(2026, 1, 1), months: 1).reminderDate, LocalDate(2026, 1, 1))
        XCTAssertEqual(Checkups.monthText(LocalDate(2025, 12, 1)), "12/2025")
    }

    func testStatus() {
        let c = hygiene() // next 9/2026
        XCTAssertEqual(c.status(today: LocalDate(2026, 7, 31)), .ok)
        XCTAssertEqual(c.status(today: LocalDate(2026, 8, 1)), .soon)
        XCTAssertEqual(c.status(today: LocalDate(2026, 9, 30)), .soon)
        XCTAssertEqual(c.status(today: LocalDate(2026, 10, 1)), .overdue)
    }

    func testMarkDoneMovesNextDateAndKeepsHistory() {
        var c = hygiene()
        c.markDone(on: LocalDate(2026, 9, 20))
        XCTAssertEqual(c.lastDate, LocalDate(2026, 9, 1))
        XCTAssertEqual(c.nextDate, LocalDate(2027, 3, 1))
        XCTAssertEqual(c.history, [LocalDate(2026, 3, 1)])
        // An older visit entered later only goes into the history.
        c.markDone(on: LocalDate(2025, 9, 14))
        XCTAssertEqual(c.lastDate, LocalDate(2026, 9, 1))
        XCTAssertEqual(c.history, [LocalDate(2025, 9, 1), LocalDate(2026, 3, 1)])
    }

    // MARK: - Titles

    func testReminderTitles() {
        XCTAssertEqual(Checkups.reminderTitle(person: "Viki", checkup: hygiene()), "Viki – objednat dentální hygienu")
        XCTAssertEqual(Checkups.reminderTitle(person: "Matěj", checkup: Checkup(personID: matej, title: "Zubař", lastDate: .today())),
                       "Matěj – objednat prohlídku u zubaře")
        XCTAssertEqual(Checkups.reminderTitle(person: "Bára", checkup: Checkup(personID: matej, title: "Gynekologie", lastDate: .today())),
                       "Bára – objednat prohlídku na gynekologii")
        XCTAssertEqual(Checkups.reminderTitle(person: "Bára", checkup: Checkup(personID: matej, title: "Oční", lastDate: .today())),
                       "Bára – objednat prohlídku na oční")
        XCTAssertEqual(Checkups.reminderTitle(person: "Bára", checkup: Checkup(personID: matej, title: "Botox", lastDate: .today())),
                       "Bára – objednat botox")
        let dentist = Checkup(personID: matej, doctor: "Zubař", title: "Preventivní prohlídka", lastDate: .today())
        XCTAssertEqual(Checkups.reminderTitle(person: "Matěj", checkup: dentist), "Matěj – objednat preventivní prohlídku u zubaře")
        let gyn = Checkup(personID: matej, doctor: "", title: "Gynekologická prohlídka", lastDate: .today())
        XCTAssertEqual(Checkups.reminderTitle(person: "Já", checkup: gyn), "Já – objednat gynekologickou prohlídku")
        let pediatr = Checkup(personID: viki, doctor: "Pediatr", title: "Preventivní prohlídka", lastDate: .today())
        XCTAssertEqual(Checkups.reminderTitle(person: "Viki", checkup: pediatr), "Viki – objednat preventivní prohlídku u pediatra")
        XCTAssertEqual(Checkups.accusative("Kontrola znamének"), "kontrolu znamének")
        XCTAssertEqual(Checkups.accusative("Očkování"), "očkování")
        XCTAssertEqual(Checkups.accusative("Mamografie"), "mamografii")
        XCTAssertEqual(Checkups.atDoctor("MUDr. Nová"), "(MUDr. Nová)")
    }

    func testIntervalText() {
        XCTAssertEqual(Checkups.intervalText(6), "6 měsíců")
        XCTAssertEqual(Checkups.intervalText(12), "1 rok")
        XCTAssertEqual(Checkups.intervalText(24), "2 roky")
        XCTAssertEqual(Checkups.intervalText(18), "18 měsíců")
    }

    // MARK: - Reminders

    func sync(_ checkups: inout [Checkup], _ planner: inout Planner, _ today: LocalDate) -> Bool {
        Checkups.syncReminders(&checkups, planner: &planner, today: today, personName: names, assignees: assignees, actor: nil)
    }

    func testMissingReminderComesBack() {
        var checkups = [hygiene()]
        var planner = emptyPlanner()
        XCTAssertTrue(sync(&checkups, &planner, LocalDate(2026, 8, 15)))
        // The check-up says "reminded", but this iPhone has no such task (lost in sync).
        var empty = emptyPlanner()
        XCTAssertTrue(sync(&checkups, &empty, LocalDate(2026, 8, 16)))
        XCTAssertEqual(empty.undatedOccurrences.count, 1)
        XCTAssertEqual(checkups[0].reminderTaskID, planner.tasks[0].id)
    }

    func testNoReminderBeforeTheMonthAhead() {
        var checkups = [hygiene()]
        var planner = emptyPlanner()
        XCTAssertFalse(sync(&checkups, &planner, LocalDate(2026, 7, 31)))
        XCTAssertTrue(planner.undatedOccurrences.isEmpty)
    }

    func testReminderComesAMonthBeforeOnceOnly() {
        var checkups = [hygiene()]
        var planner = emptyPlanner()
        XCTAssertTrue(sync(&checkups, &planner, LocalDate(2026, 8, 15)))
        XCTAssertEqual(planner.undatedOccurrences.count, 1)
        let task = planner.task(planner.undatedOccurrences[0].taskID)!
        XCTAssertEqual(task.title, "Viki – objednat dentální hygienu")
        XCTAssertEqual(task.kind, .reminder)
        XCTAssertTrue(task.isShared)
        XCTAssertEqual(checkups[0].reminderTaskID, task.id)
        // Next launches: nothing new.
        XCTAssertFalse(sync(&checkups, &planner, LocalDate(2026, 8, 16)))
        XCTAssertEqual(planner.tasks.count, 1)
    }

    func testAppNotOpenedOnTheDayStillCreatesIt() {
        var checkups = [hygiene()]
        var planner = emptyPlanner()
        XCTAssertTrue(sync(&checkups, &planner, LocalDate(2026, 10, 3)))
        XCTAssertEqual(planner.undatedOccurrences.count, 1)
    }

    func testTickingOffReminderDoesNotRecordVisitNorRecreate() throws {
        var checkups = [hygiene()]
        var planner = emptyPlanner()
        _ = sync(&checkups, &planner, LocalDate(2026, 8, 15))
        let occ = planner.undatedOccurrences[0]
        try planner.complete(occ.id, on: LocalDate(2026, 8, 16), by: nil)
        XCTAssertFalse(sync(&checkups, &planner, LocalDate(2026, 8, 17)))
        XCTAssertEqual(checkups[0].lastDate, LocalDate(2026, 3, 15))
        XCTAssertTrue(planner.undatedOccurrences.isEmpty)
        XCTAssertEqual(planner.tasks.count, 1)
    }

    func testDeletedReminderIsNotRecreated() throws {
        var checkups = [hygiene()]
        var planner = emptyPlanner()
        _ = sync(&checkups, &planner, LocalDate(2026, 8, 15))
        try planner.deleteTask(checkups[0].reminderTaskID!)
        XCTAssertFalse(sync(&checkups, &planner, LocalDate(2026, 8, 20)))
        XCTAssertTrue(planner.undatedOccurrences.isEmpty)
    }

    func testNewVisitReplacesOpenReminderAndPlansNext() {
        var checkups = [hygiene()]
        var planner = emptyPlanner()
        _ = sync(&checkups, &planner, LocalDate(2026, 8, 15))
        let oldID = checkups[0].reminderTaskID!
        checkups[0].markDone(on: LocalDate(2026, 9, 10))
        XCTAssertTrue(sync(&checkups, &planner, LocalDate(2026, 9, 10)))
        XCTAssertTrue(planner.task(oldID)!.isDeleted)
        XCTAssertNil(checkups[0].reminderTaskID)
        XCTAssertTrue(planner.undatedOccurrences.isEmpty)
        // A month before the next one (3/2027) a new reminder comes.
        XCTAssertTrue(sync(&checkups, &planner, LocalDate(2027, 2, 1)))
        XCTAssertEqual(planner.undatedOccurrences.count, 1)
        XCTAssertNotEqual(checkups[0].reminderTaskID, oldID)
    }

    func testChangedIntervalMovesReminder() {
        var checkups = [hygiene()]
        var planner = emptyPlanner()
        _ = sync(&checkups, &planner, LocalDate(2026, 8, 15))
        checkups[0].intervalMonths = 12 // next 15 Mar 2027
        XCTAssertTrue(sync(&checkups, &planner, LocalDate(2026, 8, 16)))
        XCTAssertTrue(planner.undatedOccurrences.isEmpty)
        // Back to 6 months: a fresh reminder right away, no duplicate.
        checkups[0].intervalMonths = 6
        XCTAssertTrue(sync(&checkups, &planner, LocalDate(2026, 8, 17)))
        XCTAssertEqual(planner.undatedOccurrences.count, 1)
    }

    func testRenamedCheckupRenamesOpenReminder() {
        var checkups = [hygiene()]
        var planner = emptyPlanner()
        _ = sync(&checkups, &planner, LocalDate(2026, 8, 15))
        checkups[0].title = "Preventivní prohlídka"
        checkups[0].doctor = "Zubař"
        XCTAssertTrue(sync(&checkups, &planner, LocalDate(2026, 8, 16)))
        XCTAssertEqual(planner.task(checkups[0].reminderTaskID!)!.title, "Viki – objednat preventivní prohlídku u zubaře")
        XCTAssertEqual(planner.tasks.count, 1)
    }

    func testTwoPhonesCreateTheSameReminder() {
        var a = [hygiene()]
        var b = a
        var pa = emptyPlanner()
        var pb = emptyPlanner()
        _ = sync(&a, &pa, LocalDate(2026, 8, 15))
        _ = sync(&b, &pb, LocalDate(2026, 8, 15))
        XCTAssertEqual(pa.tasks.map(\.id), pb.tasks.map(\.id))
        XCTAssertEqual(pa.occurrences.map(\.id), pb.occurrences.map(\.id))
    }

    func testDeletingCheckupRemovesOpenReminder() {
        var checkups = [hygiene()]
        var planner = emptyPlanner()
        _ = sync(&checkups, &planner, LocalDate(2026, 8, 15))
        Checkups.removeReminder(of: checkups[0], planner: &planner)
        XCTAssertTrue(planner.undatedOccurrences.isEmpty)
    }

    func testMemberIsAssigned() {
        var checkups = [Checkup(personID: matej, doctor: "Zubař", title: "Preventivní prohlídka", lastDate: LocalDate(2026, 1, 1))]
        var planner = emptyPlanner()
        _ = sync(&checkups, &planner, LocalDate(2026, 12, 1))
        XCTAssertEqual(planner.tasks[0].assigneeIDs, [matej])
    }

    // MARK: - Notifications and storage

    func testUpcomingNoticesAndPlanner() {
        let checkups = [hygiene()]
        let notices = Checkups.upcomingNotices(checkups, today: LocalDate(2026, 7, 20), personName: names)
        XCTAssertEqual(notices.map(\.day), [LocalDate(2026, 8, 1)])
        XCTAssertTrue(Checkups.upcomingNotices(checkups, today: LocalDate(2026, 5, 1), personName: names).isEmpty)
        let plan = NotificationPlanner.plan(planner: emptyPlanner(), settings: NotificationSettings(), today: LocalDate(2026, 7, 20),
                                            now: TimeOfDay(10, 0), memberID: nil, checkups: notices)
        XCTAssertTrue(plan.contains { $0.thread == "checkups" && $0.day == LocalDate(2026, 8, 1) && $0.body.hasPrefix("Viki – objednat") })
    }

    func testRecordsRoundTripAndHealthInfoStaysPrivate() throws {
        let household = Household(name: "Doma", ownerMemberID: matej)
        var state = NemoState(planner: emptyPlanner(), household: household,
                              members: [HouseholdMember(id: matej, displayName: "Matěj", avatarEmoji: "🧔", colorHex: "#000000")],
                              rooms: [], categories: [], notificationSettings: NotificationSettings())
        state.checkups = [hygiene()]
        state.checkupPersons = [CheckupPerson(id: viki, name: "Viki")]
        state.healthInfos = [HealthInfo(id: viki, bloodType: "A+", birthNumber: "240101/1234")]
        let records = try RecordCodec.records(from: state)
        XCTAssertEqual(records.first { $0.kind == .healthInfo }?.isShared, false)
        XCTAssertEqual(records.first { $0.kind == .checkup }?.isShared, true)
        XCTAssertEqual(records.first { $0.kind == .checkupPerson }?.isShared, true)
        let back = try XCTUnwrap(RecordCodec.state(from: records)).state
        XCTAssertEqual(back.checkups, state.checkups)
        XCTAssertEqual(back.checkupPersons, state.checkupPersons)
        XCTAssertEqual(back.healthInfos, state.healthInfos)
        XCTAssertEqual(back.healthInfos[0].filled.map(\.label), ["Krevní skupina", "Rodné číslo"])
    }

    func testFamilyTable() {
        let h = UUID()
        let bara = UUID()
        let ids = ["bara": bara, "matej": matej, "viki": viki, "oliver": CheckupFamilyTable.oliver(household: h).id]
        let table = CheckupFamilyTable.checkups(household: h) { ids[$0] }
        XCTAssertEqual(table.count, 15)
        XCTAssertEqual(table.map(\.id), CheckupFamilyTable.checkups(household: h) { ids[$0] }.map(\.id))
        let vikiGP = table.first { $0.personID == viki && $0.title == "Praktický lékař" }!
        XCTAssertEqual(vikiGP.nextDate, LocalDate(2028, 4, 1))
        let gyn = table.first { $0.title == "Gynekologie" }!
        XCTAssertEqual(gyn.status(today: LocalDate(2026, 12, 21)), .overdue)
        // Without Matěj only his rows are left out.
        XCTAssertEqual(CheckupFamilyTable.checkups(household: h) { $0 == "matej" ? nil : ids[$0] }.count, 12)
    }

    /// 3/2026 + 6 months: due in 9/2026, overdue from 10/2026.
    func testOverdueCheckupIsRemindedAgainEveryMonth() throws {
        var checkups = [hygiene()]
        var planner = emptyPlanner()
        func day(_ d: LocalDate) -> Date { d.at(hour: 12, minute: 0) }
        _ = sync(&checkups, &planner, LocalDate(2026, 8, 15))
        try planner.complete(planner.undatedOccurrences[0].id, on: LocalDate(2026, 8, 16), by: nil, now: day(LocalDate(2026, 8, 16)))
        // Still time: quiet.
        XCTAssertFalse(sync(&checkups, &planner, LocalDate(2026, 9, 30)))
        // The month has passed without a visit: back, once.
        XCTAssertTrue(sync(&checkups, &planner, LocalDate(2026, 10, 1)))
        XCTAssertEqual(planner.undatedOccurrences.count, 1)
        XCTAssertFalse(sync(&checkups, &planner, LocalDate(2026, 10, 2)))
        // Deleted: quiet until the next month.
        try planner.deleteTask(XCTUnwrap(checkups[0].reminderTaskID), now: day(LocalDate(2026, 10, 5)))
        XCTAssertFalse(sync(&checkups, &planner, LocalDate(2026, 10, 31)))
        XCTAssertTrue(sync(&checkups, &planner, LocalDate(2026, 11, 1)))
        XCTAssertEqual(planner.undatedOccurrences.count, 1)
        // The visit is recorded: the reminder goes away.
        checkups[0].markDone(on: LocalDate(2026, 11, 10))
        XCTAssertTrue(sync(&checkups, &planner, LocalDate(2026, 11, 10)))
        XCTAssertTrue(planner.undatedOccurrences.isEmpty)
    }

    func testTextOnColouredSurfacesIsReadable() {
        let white: Contrast.RGB = (1, 1, 1), ink: Contrast.RGB = (0x20 / 255, 0x24 / 255, 0x2E / 255)
        for r in stride(from: 0.0, through: 1, by: 0.1) {
            for g in stride(from: 0.0, through: 1, by: 0.1) {
                for b in stride(from: 0.0, through: 1, by: 0.1) {
                    let fill = Contrast.filled((r, g, b))
                    XCTAssertGreaterThanOrEqual(Contrast.ratio(fill.surface, fill.darkText ? ink : white), 4.5, "\(r) \(g) \(b)")
                    XCTAssertGreaterThanOrEqual(Contrast.ratio(Contrast.underWhite((r, g, b)), white), 4.5)
                }
            }
        }
        // Yellow keeps its colour and gets dark text.
        XCTAssertTrue(Contrast.filled((0.97, 0.79, 0.28)).darkText)
    }

    func testColouredTextIsReadable() {
        // Yellow, orange, pink, turquoise, blue and the postponed label of both modes.
        let colors: [Contrast.RGB] = [(1, 0.8, 0), (0.91, 0.64, 0.23), (0.96, 0.71, 0.31), (0.95, 0.55, 0.7), (0.13, 0.71, 0.65), (0.3, 0.6, 0.96)]
        for c in colors {
            for dark in [false, true] {
                let base = dark ? Contrast.darkSurface : Contrast.lightSurface
                XCTAssertGreaterThanOrEqual(Contrast.ratio(Contrast.readable(c, dark: dark), base), 4.5)
            }
        }
        // What is readable already stays as it is.
        XCTAssertEqual(Contrast.readable((0.2, 0.1, 0.1), dark: false).r, 0.2)
    }

    func testRecipientsChooseWhoGetsTheReminder() throws {
        var checkups = [hygiene()]
        var planner = emptyPlanner()
        // Viki isn't a member: by default everyone.
        _ = sync(&checkups, &planner, LocalDate(2026, 8, 1))
        let id = try XCTUnwrap(checkups[0].reminderTaskID)
        XCTAssertEqual(planner.task(id)?.assigneeIDs, [])
        // Only Bára from now on: the open reminder follows.
        recipients = [CheckupRecipients(id: viki, memberIDs: [bara])]
        XCTAssertTrue(sync(&checkups, &planner, LocalDate(2026, 8, 2)))
        XCTAssertEqual(planner.task(id)?.assigneeIDs, [bara])
        // Both parents.
        recipients = [CheckupRecipients(id: viki, memberIDs: [bara, matej])]
        XCTAssertTrue(sync(&checkups, &planner, LocalDate(2026, 8, 3)))
        XCTAssertEqual(Set(planner.task(id)!.assigneeIDs), [bara, matej])
        XCTAssertFalse(sync(&checkups, &planner, LocalDate(2026, 8, 4)))
        XCTAssertEqual(planner.tasks.count, 1)
    }

    func testRecipientsDefaults() {
        let m = UUID()
        XCTAssertEqual(CheckupRecipients.members(for: m, in: [], active: [m]), [m])
        XCTAssertEqual(CheckupRecipients.members(for: m, in: [], active: []), [])
        XCTAssertEqual(CheckupRecipients.members(for: m, in: [CheckupRecipients(id: m, memberIDs: [])], active: [m]), [])
        // Someone who left the household: everyone gets it, not nobody.
        XCTAssertEqual(CheckupRecipients.members(for: viki, in: [CheckupRecipients(id: viki, memberIDs: [m])], active: [bara]), [])
    }

    func testSeededChildIsTheSameOnEveryPhone() {
        let h = UUID()
        XCTAssertEqual(CheckupPerson.seededChild(household: h).id, CheckupPerson.seededChild(household: h).id)
    }
}
