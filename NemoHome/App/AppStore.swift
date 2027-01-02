import Foundation
import UIKit
import CloudKit
import Observation
import WidgetKit
import NemoCore

/// Everything the app shows, plus the actions behind every button.
///
/// Phase 2 keeps the state in a JSON file in Application Support, so the prototype
/// already remembers changes. Phase 3 swaps this for Core Data + CloudKit behind the
/// same API; the views won't change.
@Observable
@MainActor
final class AppStore {
    var planner: Planner
    var household: Household
    var members: [HouseholdMember]
    var rooms: [Room]
    var categories: [NemoCore.Category]
    var notificationSettings: NotificationSettings
    /// Fish sent between household members.
    var nudges: [FishNudge] = []
    /// The shared shopping list (and everything bought before).
    var shopping: [ShoppingItem] = []
    /// Birthdays, name days and anniversaries.
    var occasions: [Occasion] = []
    var loyaltyCards: [LoyaltyCard] = []
    /// Looks back closed on Today without writing anything (this iPhone only).
    private var closedLookbacks = Set(UserDefaults.standard.stringArray(forKey: "closedGoalLookbacks") ?? [])
    /// Resolutions and long-term goals.
    var goals: [Goal] = []
    /// Preventive check-ups, the extra people they are for (a child) and private health details.
    var checkups: [Checkup] = []
    var checkupPersons: [CheckupPerson] = []
    var healthInfos: [HealthInfo] = []
    /// Who gets each person's check-up reminders.
    var checkupRecipients: [CheckupRecipients] = []
    /// The days the couple counts from (relationship, wedding).
    var togetherDates: [TogetherDate] = []
    /// The separate list for the cleaner; never part of chores or statistics.
    var cleanerTasks: [CleanerTask] = []
    /// "Co si vzít dál" from the looks back at the goals.
    var goalReflections: [GoalReflection] = []
    /// Set by a tap on a "you're at the shop" notification: that card is shown full screen.
    var openCardID: UUID?
    /// Set by a tap on a goal's check-in notification: its check-in sheet opens.
    var openGoalCheckIn: Goal?
    /// A shopping list shared to NEMO from another app (Cookidoo), to confirm in the import sheet.
    var pendingShoppingImport: String?
    var today: LocalDate
    var toast: Toast?
    /// Bumped on every completion; drives the success haptic.
    var successTick = 0

    private var undoSnapshot: Planner?
    /// What "Zpět" does for changes outside the planner (the shopping list).
    private var undoAction: (() -> Void)?
    /// Tasks that left the cleaner's list by copying it, while the toast still offers "Zpět".
    private var copiedCleanerTasks: [CleanerTask] = []
    /// The database (Core Data). Nil only if it couldn't be opened; then the JSON file is used.
    private let database: CoreDataStore?
    /// The pre-0.7 JSON file: imported once into the database, and the fallback store.
    private let jsonURL: URL?
    /// What the database holds right now, so a save writes only what changed.
    private var persisted: [StoredRecord] = []
    private var remoteChangeObserver: NSObjectProtocol?

    /// Who uses this iPhone (kept on the device, not in the shared household).
    private(set) var deviceMemberID: UUID?
    /// True once this iPhone joined a household someone else shared.
    private(set) var isInJoinedHousehold = false
    /// The running app's store, for invitations opened from Messages or Mail (see `SceneDelegate`).
    static weak var live: AppStore?
    /// Set while a joined household is still downloading: nothing is written until it is complete,
    /// so a placeholder household can never end up in someone else's shared data.
    private var holdSaves = false

    struct Toast: Identifiable, Equatable {
        let id = UUID()
        let message: String
        let canUndo: Bool
    }

    /// `testDatabase`: tests give an `inMemory` store a throw-away database.
    init(inMemory: Bool = false, testDatabase: CoreDataStore? = nil) {
        let today = LocalDate.today()
        self.today = today
        if inMemory {
            database = testDatabase
            jsonURL = nil
        } else {
            let url = NemoStorage.stateURL()
            // 0.4: the data moved to the App Group container shared with the widgets.
            let legacy = NemoStorage.legacyURL()
            if legacy != url, !FileManager.default.fileExists(atPath: url.path),
               FileManager.default.fileExists(atPath: legacy.path) {
                try? FileManager.default.copyItem(at: legacy, to: url)
            }
            jsonURL = url
            // 0.8: mirrored to iCloud. Without iCloud (signed out, capability missing) it stays local.
            database = CoreDataStore.open(cloud: true)
        }

        var loaded: NemoState?
        var importFromJSON = false
        if let database, let records = try? database.loadRecords(), let decoded = RecordCodec.state(from: records),
           !decoded.state.members.isEmpty {
            loaded = decoded.state
            persisted = records
        } else if database?.hasJoinedHousehold == true {
            holdSaves = true
        } else if let jsonURL, let saved = NemoStorage.load(from: jsonURL) {
            // 0.7: first start with the database – bring everything over from the old file.
            loaded = saved
            importFromJSON = database != nil
        }
        let state = loaded ?? {
            let sample = SampleData.make(today: today)
            return NemoState(planner: sample.planner, household: sample.household, members: sample.members,
                             rooms: sample.rooms, categories: sample.categories,
                             notificationSettings: NotificationSettings())
        }()
        planner = state.planner
        household = state.household
        members = state.members
        rooms = Self.withMatchingIcons(state.rooms)
        categories = state.categories
        notificationSettings = state.notificationSettings
        nudges = state.nudges
        shopping = state.shopping
        occasions = state.occasions
        loyaltyCards = state.loyaltyCards
        goals = state.goals
        checkups = state.checkups
        checkupPersons = state.checkupPersons
        healthInfos = state.healthInfos
        checkupRecipients = state.checkupRecipients
        togetherDates = state.togetherDates
        cleanerTasks = state.cleanerTasks
        goalReflections = state.goalReflections

        // 0.10: telling you when someone else finishes a household chore is on by default.
        if !UserDefaults.standard.bool(forKey: "sharedChangesOn10") {
            UserDefaults.standard.set(true, forKey: "sharedChangesOn10")
            notificationSettings.sharedChanges = true
        }

        // 0.8: "who am I" moves from the shared data to this device.
        deviceMemberID = inMemory ? state.member(forDevice: nil)?.id : NemoStorage.deviceMemberID
        if deviceMemberID == nil, let migrated = state.member(forDevice: nil)?.id {
            deviceMemberID = migrated
            NemoStorage.deviceMemberID = migrated
        }
        isInJoinedHousehold = database?.hasJoinedHousehold ?? false

        planner.purgeTrash(olderThan: 30)
        // (Version 0.3 moved the demo chores of 0.2 to the trash here, once per install. It ran again on
        // a freshly installed iPhone and emptied Domov for the whole household (0.26.1), so it's gone.)
        UserDefaults.standard.set(true, forKey: "removedDemoChores03")
        // Version 0.6: reminders never have a date. Open dated ones become plain reminders once.
        if !UserDefaults.standard.bool(forKey: "undatedReminders06") {
            UserDefaults.standard.set(true, forKey: "undatedReminders06")
            for occ in planner.liveOccurrences where occ.isOpen && !occ.isUndated
                && planner.task(occ.taskID)?.kind == .reminder && planner.task(occ.taskID)?.isRecurring == false {
                try? planner.removeDate(occ.id, today: today, by: nil)
            }
        }

        // Reminders for check-ups whose day came while the app wasn't running.
        if !holdSaves { _ = updateCheckupReminders() }

        // Writes only what differs from the database (everything on the first import).
        let saved = save()
        if saved { UserDefaults.standard.set(true, forKey: "roomIconsByName0117") }
        if importFromJSON && saved, let jsonURL {
            // Keep the old file as a backup instead of deleting it.
            let backup = jsonURL.deletingLastPathComponent().appendingPathComponent("nemo-state.backup.json")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.moveItem(at: jsonURL, to: backup)
        }

        if !inMemory { AppStore.live = self }

        // Changes written by the widget and arriving from iCloud land here.
        if let coordinator = database?.container.persistentStoreCoordinator {
            remoteChangeObserver = NotificationCenter.default.addObserver(
                forName: .NSPersistentStoreRemoteChange, object: coordinator, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.reloadFromDisk() }
            }
        }
    }

    static let preview = AppStore(inMemory: true)

    /// Shown in Settings.
    var storageDescription: String {
        guard let database else { return "Záložní soubor" }
        return database.isCloudEnabled ? "Databáze + iCloud" : "Databáze v telefonu"
    }

    var isCloudEnabled: Bool { database?.isCloudEnabled ?? false }

    // MARK: - Persistence

    private var currentState: NemoState {
        NemoState(planner: planner, household: household, members: members, rooms: rooms,
                  categories: categories, notificationSettings: notificationSettings,
                  nudges: nudges.filter { $0.isFresh() }, shopping: shopping, occasions: occasions,
                  loyaltyCards: loyaltyCards, goals: goals, checkups: checkups, checkupPersons: checkupPersons,
                  healthInfos: healthInfos, checkupRecipients: checkupRecipients,
                  togetherDates: togetherDates, cleanerTasks: cleanerTasks, goalReflections: goalReflections)
    }

    @discardableResult
    /// 0.11.3: rooms with the generic house (or an icon iOS doesn't know) get the Apple icon matching their name.
    private static func withMatchingIcons(_ rooms: [Room]) -> [Room] {
        rooms.map { room in
            var room = room
            // 0.11.7: once, every room whose name we recognise gets its matching icon, whatever it had.
            if !UserDefaults.standard.bool(forKey: "roomIconsByName0117"), let suggested = RoomIcons.suggestedSymbol(for: room.name) {
                room.symbolName = suggested
                return room
            }
            guard room.symbolName == "house" || UIImage(systemName: room.symbolName) == nil else { return room }
            room.symbolName = RoomIcons.suggestedSymbol(for: room.name) ?? "house"
            return room
        }
    }

    private func save() -> Bool {
        if holdSaves { return true }
        do {
            if let database {
                let records = try RecordCodec.records(from: currentState)
                try database.apply(RecordCodec.changes(from: persisted, to: records))
                persisted = records
            } else if let jsonURL {
                try NemoStorage.save(currentState, to: jsonURL)
            } else {
                return true
            }
            WidgetCenter.shared.reloadAllTimelines()
            scheduleNotifications()
            return true
        } catch {
            show("Uložení se nepovedlo: \(error.localizedDescription)", undo: false)
            return false
        }
    }

    func scheduleNotifications() {
        NotificationScheduler.reschedule(planner: planner, settings: notificationSettings, today: today, memberID: me.id,
                                         shopping: AppFeature.shopping.isOn ? shopping : [],
                                         occasions: AppFeature.occasions.isOn ? occasions : [],
                                         weeklyReport: AppFeature.weeklyReport.isOn,
                                         goals: AppFeature.goals.isOn ? visibleGoals : [],
                                         checkups: AppFeature.checkups.isOn
                                             ? checkupNotices() : [])
        LoyaltyReminders.shared.refresh(AppFeature.loyaltyCards.isOn ? visibleLoyaltyCards : [])
    }

    /// Picks up changes made elsewhere (ticking something off in a widget).
    func reloadFromDisk() {
        let before = currentState
        let state: NemoState
        if let database {
            isInJoinedHousehold = database.hasJoinedHousehold
            guard let records = try? database.loadRecords(), Set(records) != Set(persisted) else { return }
            guard let decoded = RecordCodec.state(from: records) else {
                // Your household vanished from the database (iCloud removes it when sharing is
                // stopped). The app still has everything, so it writes it back instead of losing it.
                // Not while a joined household is still arriving: that would mix two households.
                if isInJoinedHousehold {
                    holdSaves = true
                } else if !records.contains(where: { $0.kind == .household }) {
                    persisted = records
                    save()
                }
                return
            }
            // A joined household arrives piece by piece: wait until its members are here,
            // and don't write anything meanwhile.
            if decoded.state.members.isEmpty {
                holdSaves = true
                return
            }
            persisted = records
            holdSaves = false
            state = decoded.state
        } else if let jsonURL, let saved = NemoStorage.load(from: jsonURL) {
            state = saved
        } else {
            return
        }
        planner = state.planner
        household = state.household
        members = state.members
        rooms = Self.withMatchingIcons(state.rooms)
        categories = state.categories
        notificationSettings = state.notificationSettings
        nudges = state.nudges
        shopping = state.shopping
        occasions = state.occasions
        loyaltyCards = state.loyaltyCards
        goals = state.goals
        checkups = state.checkups
        checkupPersons = state.checkupPersons
        healthInfos = state.healthInfos
        checkupRecipients = state.checkupRecipients
        togetherDates = state.togetherDates
        cleanerTasks = state.cleanerTasks
        goalReflections = state.goalReflections
        // What someone else did in the shared household (arrives through iCloud).
        // (Not when a whole household just arrived after joining: that isn't news, it's everything.)
        if before.household.id == state.household.id {
            NotificationScheduler.post(HouseholdNews.items(old: before, new: state, me: me.id, settings: notificationSettings))
        }
        scheduleNotifications()
    }

    /// Called when the app becomes active, so "today" rolls over at midnight.
    func refreshDay() {
        reloadFromDisk()
        if AppFeature.listImport.isOn, AppFeature.shopping.isOn, let shared = NemoStorage.takeShoppingImport() {
            pendingShoppingImport = shared
        }
        let now = LocalDate.today()
        if now != today { today = now }
        saveDailyBackup()
        mergeDuplicateProfiles()
        moveSpicesToOwnAisle()
        migrateChallenges0160()
        resetChallengeAnswers0205()
        applyPendingGoalAnswers()
        closeEndedChallenges()
        restoreLostChores0262()
        trashDemoChores0264()
        releasePastReminders()
        if !holdSaves, updateCheckupReminders() { save() }
    }

    /// Once a day: the whole household into this iPhone's own folder (not iCloud), kept 14 days,
    /// so it can go back to any of those days (Nastavení › Data › Automatické zálohy).
    func saveDailyBackup() {
        guard !holdSaves, database != nil, AppFeature.autoBackup.isOn else { return }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        _ = try? DailyBackups.standard.saveIfNeeded(
            NemoBackup(state: currentState, meID: deviceMemberID, appVersion: version), today: today)
    }

    /// 0.26.2: brings back the household chores that the old demo-chores step trashed all at once on
    /// Matěj's freshly installed iPhone (21 Dec). Once per iPhone, after the household data is here.
    func restoreLostChores0262() {
        let flag = "restoreLostChores0262"
        guard !holdSaves, !UserDefaults.standard.bool(forKey: flag), !planner.tasks.isEmpty, !rooms.isEmpty else { return }
        UserDefaults.standard.set(true, forKey: flag)
        let lost = planner.massDeletedHomeTasks(existingRooms: Set(rooms.map(\.id)))
        guard !lost.isEmpty else { return }
        perform("Vráceno \(Czech.count(lost.count, "úkol", "úkoly", "úkolů")) z Koše") { p in
            for id in lost { try p.restoreTask(id) }
        }
    }

    /// 0.26.4: the restore in 0.26.2 also brought back the 0.2 demo chores (they were in the trash
    /// together). She never wants demo chores: they go back to the trash, her own chores stay.
    func trashDemoChores0264() {
        let flag = "trashDemoChores0264"
        guard !holdSaves, !UserDefaults.standard.bool(forKey: flag), !planner.tasks.isEmpty else { return }
        UserDefaults.standard.set(true, forKey: flag)
        let demo = planner.demoHomeTasks
        guard !demo.isEmpty else { return }
        perform(nil) { p in for id in demo { try p.deleteTask(id) } }
    }

    /// A reminder put on a day that passed unticked stays on Today without a date (never overdue).
    func releasePastReminders() {
        guard !holdSaves else { return }
        let ids = planner.pastDatedReminders(today: today)
        guard !ids.isEmpty else { return }
        perform(nil) { p in for id in ids { try p.removeDate(id, today: self.today, by: nil) } }
    }

    /// Koš › Obnovit vše.
    func restoreAllFromTrash() {
        let ids = planner.deletedTasks.map(\.id)
        guard !ids.isEmpty else { return }
        perform("Obnoveno \(Czech.count(ids.count, "úkol", "úkoly", "úkolů"))") { p in for id in ids { try p.restoreTask(id) } }
    }

    // MARK: - Backup file

    /// Everything in one JSON file, to move data to another install (e.g. TestFlight).
    func backupData() throws -> Data {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return try NemoBackup(state: currentState, meID: deviceMemberID, appVersion: version).encoded()
    }

    /// Replaces all data with the backup's (the old data can be brought back with Zpět until the next change).
    func restore(from backup: NemoBackup) {
        undoSnapshot = nil
        apply(backup.state)
        if let meID = backup.meID, members.contains(where: { $0.id == meID }) { chooseMe(meID) }
        if save() {
            show("Záloha obnovena: \(Czech.count(planner.habits.count, "návyk", "návyky", "návyků")), "
                 + Czech.count(planner.activeTasks.count, "úkol", "úkoly", "úkolů"), undo: false)
        }
    }

    /// Puts a whole state into the store (without saving).
    private func apply(_ state: NemoState) {
        planner = state.planner
        household = state.household
        members = state.members
        rooms = Self.withMatchingIcons(state.rooms)
        categories = state.categories
        notificationSettings = state.notificationSettings
        nudges = state.nudges
        shopping = state.shopping
        occasions = state.occasions
        loyaltyCards = state.loyaltyCards
        goals = state.goals
        checkups = state.checkups
        checkupPersons = state.checkupPersons
        healthInfos = state.healthInfos
        checkupRecipients = state.checkupRecipients
        togetherDates = state.togetherDates
        cleanerTasks = state.cleanerTasks
        goalReflections = state.goalReflections
    }

    /// 0.26.11: profiles with the same name (Matěj twice after joining) become one. Everything the
    /// duplicate had moves to the kept profile; the duplicate stays stored as removed. Runs whenever
    /// the app opens, so references written later by a not-yet-updated iPhone are moved over too.
    /// Today's automatic backup is taken before it.
    func mergeDuplicateProfiles() {
        guard !holdSaves, !members.isEmpty else { return }
        var state = currentState
        let merged = state.mergeDuplicateMembers()
        let map = state.memberMergeMap()
        if merged {
            apply(state)
            save()
        }
        if let mine = deviceMemberID, let target = map[mine], members.contains(where: { $0.id == target }) {
            chooseMe(target)
        }
    }

    // MARK: - Toast + undo

    private func show(_ message: String, undo: Bool = true) {
        copiedCleanerTasks = []
        undoAction = nil
        toast = Toast(message: message, canUndo: undo && undoSnapshot != nil)
    }

    /// A toast whose "Zpět" runs `undo`.
    private func show(_ message: String, undo: @escaping () -> Void) {
        copiedCleanerTasks = []
        undoAction = undo
        toast = Toast(message: message, canUndo: true)
    }

    /// Runs a planner change with an undo snapshot and saves.
    private func perform(_ message: String?, _ change: (inout Planner) throws -> Void) {
        let before = planner
        do {
            try change(&planner)
            undoSnapshot = before
            save()
            if let message { show(message) }
            celebrateNewBadges()
        } catch {
            planner = before
            show("Akci nelze provést", undo: false)
        }
    }

    func undo() {
        if !copiedCleanerTasks.isEmpty {
            cleanerTasks.restore(copiedCleanerTasks)
            copiedCleanerTasks = []
            toast = nil
            save()
            return
        }
        if let undoAction {
            self.undoAction = nil
            toast = nil
            undoAction()
            return
        }
        guard let snapshot = undoSnapshot else { return }
        planner = snapshot
        undoSnapshot = nil
        toast = nil
        // Says so: what came back may be out of sight, further down the page.
        if save() { show("Vráceno zpět", undo: false) }
    }

    // MARK: - Lookups

    var me: HouseholdMember {
        members.first { $0.id == deviceMemberID } ?? members.first(where: \.isCurrentUser) ?? members.first
            ?? Self.placeholderMember
    }

    /// Stands in for "me" while a joined household is still downloading and has no members yet
    /// (indexing the empty list crashed the app right after accepting an invitation).
    private static let placeholderMember = HouseholdMember(
        id: UUID(uuidString: "00000000-0000-0000-0000-00000000E0E0")!, displayName: "Já", avatarEmoji: "🐠",
        colorHex: "#F28C38")

    /// True when this iPhone doesn't know which member it belongs to (after joining a household).
    var needsIdentity: Bool { !members.contains { $0.id == deviceMemberID && $0.status != .removed } }

    func isMe(_ member: HouseholdMember) -> Bool { member.id == me.id }
    /// Me and my namesake profiles (left over from before joining the household): a task assigned
    /// to "Matěj" counts as Matěj's on his phone whichever of his profiles it went to.
    var myMemberIDs: Set<UUID> {
        let key = ShoppingItem.key(me.displayName)
        return Set(members.filter { $0.status != .removed && ShoppingItem.key($0.displayName) == key }.map(\.id))
            .union([me.id])
    }
    /// Active members without the unused namesakes left over from before joining the household.
    var activeMembers: [HouseholdMember] { currentState.usedMembers(deviceMemberID: deviceMemberID) }
    /// Rooms in the user's order; an active seasonal challenge room always comes first and an
    /// ended one is gone.
    var sortedRooms: [Room] {
        let visible = rooms.filter { !$0.isChallenge || $0.isActiveChallenge(on: today) }
        return visible.filter(\.isChallenge) + visible.filter { !$0.isChallenge }.sorted { $0.sortIndex < $1.sortIndex }
    }

    func task(_ id: UUID) -> TaskItem? { planner.task(id) }
    func task(for occ: TaskOccurrence) -> TaskItem? { planner.task(occ.taskID) }
    /// Who has this occurrence: with taking turns only the person who is up (see `ChoreRotation`).
    func assigneeIDs(for occ: TaskOccurrence) -> [UUID] { planner.assigneeIDs(for: occ) }
    func room(_ id: UUID?) -> Room? { id.flatMap { id in rooms.first { $0.id == id } } }
    func member(_ id: UUID?) -> HouseholdMember? { id.flatMap { id in members.first { $0.id == id } } }
    func category(_ id: UUID?) -> NemoCore.Category? { id.flatMap { id in categories.first { $0.id == id } } }

    func title(of occ: TaskOccurrence) -> String {
        occ.overrideTitle ?? task(for: occ)?.title ?? occ.titleSnapshot
    }

    // MARK: - Today

    var overdue: [TaskOccurrence] { planner.overdueOccurrences(today: today) }

    /// Today's occurrences of one kind: open first, then done/skipped.
    func todayOccurrences(_ kind: TaskItem.Kind) -> [TaskOccurrence] {
        let open = planner.openOccurrences(on: today)
        let closed = planner.closedOccurrences(on: today)
        return (open + closed).filter { task(for: $0)?.kind == kind }.sorted(by: occurrenceOrder)
    }

    func upcoming(days: Int = 7) -> [TaskOccurrence] {
        planner.upcomingOccurrences(after: today, through: today.adding(days: days))
    }

    /// Open before closed; then by time, priority and title.
    func occurrenceOrder(_ a: TaskOccurrence, _ b: TaskOccurrence) -> Bool {
        if a.isOpen != b.isOpen { return a.isOpen }
        if a.effectiveDate != b.effectiveDate { return a.effectiveDate < b.effectiveDate }
        let ta = a.overrideTime ?? task(for: a)?.dueTime
        let tb = b.overrideTime ?? task(for: b)?.dueTime
        if ta != tb { return (ta ?? TimeOfDay(24, 0)) < (tb ?? TimeOfDay(24, 0)) }
        let pa = task(for: a)?.priority ?? .none, pb = task(for: b)?.priority ?? .none
        if pa != pb { return pa > pb }
        return title(of: a).localizedCompare(title(of: b)) == .orderedAscending
    }

    var activeHabits: [Habit] {
        planner.habits.filter { !$0.isArchived }.sorted { $0.sortIndex < $1.sortIndex }
    }

    /// Habits listed on a given day, each with the day its check-in belongs to. Habits left undone
    /// on their last day are listed on today (her rule), not on that past day.
    func habits(on day: LocalDate) -> [(habit: Habit, day: LocalDate)] {
        activeHabits.compactMap { habit in
            if day == today { return planner.habitDay(habit, today: today).map { (habit, $0) } }
            let status = habitStatus(habit, on: day)
            guard status != .notScheduled && status != .paused,
                  !planner.isHabitMovedToToday(habit, from: day, today: today) else { return nil }
            return (habit, day)
        }
    }

    func habitStatus(_ habit: Habit, on day: LocalDate) -> HabitDayStatus {
        HabitStats.status(of: habit, on: day, today: today, completions: planner.habitCompletions)
    }

    func habitSummary(_ habit: Habit) -> HabitSummary {
        HabitStats.summary(of: habit, today: today, completions: planner.habitCompletions)
    }

    func doneSlots(_ habit: Habit, on day: LocalDate) -> Int {
        Set(planner.habitCompletions.filter { $0.habitID == habit.id && $0.date == day && $0.status == .done }.map(\.slot)).count
    }

    // MARK: - Task actions

    /// A household (or shared) task that isn't only mine waits for "Kdo to udělal?".
    var askingWhoDid: TaskOccurrence?

    /// Completes a task. When it isn't clear who did it, asks first (see `askingWhoDid`).
    func complete(_ occ: TaskOccurrence, note: String = "") {
        if needsWhoDidIt(occ) {
            askingWhoDid = occ
            return
        }
        complete(occ, by: me.id, note: note)
    }

    func complete(_ occ: TaskOccurrence, by memberID: UUID, note: String = "") {
        askingWhoDid = nil
        let who = memberID == me.id ? "" : " (\(member(memberID)?.displayName ?? ""))"
        perform("\(Whimsy.cheer()) Splněno: \(title(of: occ))\(who)") {
            _ = try $0.complete(occ.id, on: today, by: memberID, note: note)
        }
        successTick += 1
    }

    /// Only tasks that are mine alone are clear; everything shared asks who did it.
    func needsWhoDidIt(_ occ: TaskOccurrence) -> Bool {
        guard activeMembers.count > 1, let task = task(for: occ) else { return false }
        guard task.kind == .home || task.isShared else { return false }
        return task.assigneeIDs != [me.id]
    }

    func skip(_ occ: TaskOccurrence) {
        perform("Přeskočeno: \(title(of: occ))") { _ = try $0.skip(occ.id, on: today, by: me.id) }
    }

    func postpone(_ occ: TaskOccurrence, to date: LocalDate) {
        // Already there: nothing to move, so no message and no "Zpět" either.
        // (`occ` may be older than what is stored, so it is looked up again.)
        let now = planner.occurrence(occ.id) ?? occ
        guard now.isUndated || now.effectiveDate != date else { return }
        perform("Přesunuto na \(CzechFormat.relative(date, today: today).lowercased())") {
            try $0.postpone(occ.id, to: date, by: me.id)
        }
    }

    func postponeToTomorrow(_ occ: TaskOccurrence) {
        postpone(occ, to: max(today, occ.effectiveDate).adding(days: 1))
    }

    func setDate(_ occ: TaskOccurrence, to date: LocalDate) {
        let now = planner.occurrence(occ.id) ?? occ
        guard now.isUndated || now.effectiveDate != date else { return }
        perform("Připomínka na \(CzechFormat.relative(date, today: today).lowercased())") {
            try $0.setDate(occ.id, to: date, by: me.id)
        }
    }

    func removeDate(_ occ: TaskOccurrence) {
        perform("Bez termínu") { try $0.removeDate(occ.id, today: today, by: me.id) }
    }

    func reopen(_ occ: TaskOccurrence) {
        perform("Vráceno mezi otevřené") { try $0.reopen(occ.id, by: me.id) }
    }

    func setNote(_ note: String, on occ: TaskOccurrence) {
        perform(nil) { try $0.setNote(note, on: occ.id) }
    }

    func editOccurrenceOnly(_ occ: TaskOccurrence, title: String?, time: TimeOfDay?, date: LocalDate?) {
        perform("Upraven jen tento výskyt") {
            try $0.editOccurrenceOnly(occ.id, title: title, time: time, date: date, by: me.id)
        }
    }

    /// `date == nil` adds a reminder without a date. `lastDone` starts a chore's timetable from that day.
    func addTask(_ task: TaskItem, date: LocalDate?, lastDone: LocalDate? = nil) {
        var task = task
        task.createdBy = me.id
        perform("Přidáno: \(task.title)") {
            _ = $0.addTask(task, date: date, lastDone: lastDone, actor: me.id, today: today)
        }
    }

    var undated: [TaskOccurrence] { planner.undatedOccurrences }

    func updateTask(_ task: TaskItem) {
        perform("Uloženo") { try $0.updateTask(task, today: today, by: me.id) }
    }

    /// "Předat": the current turn goes to the next person and the order goes on from them.
    func passTurn(_ taskID: UUID) {
        guard let next = member(planner.nextInTurn(of: taskID)) else { return }
        perform("Na řadě je \(next.displayName)") { $0.passTurn(of: taskID) }
    }

    func deleteTask(_ taskID: UUID) {
        let name = task(taskID)?.title ?? ""
        perform("Smazáno: \(name)") { try $0.deleteTask(taskID) }
    }

    func restoreTask(_ taskID: UUID) {
        perform("Obnoveno") { try $0.restoreTask(taskID) }
    }

    func duplicateTask(_ taskID: UUID) {
        perform("Zduplikováno") { _ = try $0.duplicateTask(taskID, today: today, actor: me.id) }
    }

    /// Moves every household chore to the trash (restorable for 30 days).
    func deleteAllHomeTasks() {
        let ids = planner.activeTasks.filter { $0.kind == .home }.map(\.id)
        perform("Úkoly domácnosti přesunuty do Koše") { p in for id in ids { try p.deleteTask(id) } }
    }

    func emptyTrash() {
        perform("Koš vysypán") { $0.purgeTrash(olderThan: 0, now: Date().addingTimeInterval(1)) }
    }

    // MARK: - Habit actions

    /// One tap: marks the next check-in done; when all are done, a tap clears the day.
    func toggleHabit(_ habit: Habit, on day: LocalDate? = nil) {
        let day = day ?? today
        let done = doneSlots(habit, on: day)
        if done >= habit.timesPerDay {
            perform(nil) { p in
                for slot in 0..<habit.timesPerDay { p.setHabit(habit.id, on: day, slot: slot, status: nil) }
            }
        } else {
            perform(done + 1 == habit.timesPerDay ? "\(habit.emoji.hasPrefix("sf:") ? "✓" : habit.emoji) \(habit.name) splněno" : nil) {
                $0.setHabit(habit.id, on: day, slot: done, status: .done)
            }
            successTick += 1
        }
    }

    func setHabit(_ habit: Habit, on day: LocalDate, status: HabitCheckStatus?) {
        let message: String? = switch status {
        case .done: "Splněno"
        case .skipped: "Přeskočeno – nepočítá se jako splněné"
        case .missed: "Zapsáno jako nesplněné"
        case nil: nil
        }
        perform(message) { p in
            for slot in 0..<max(1, habit.timesPerDay) { p.setHabit(habit.id, on: day, slot: slot, status: status) }
        }
    }

    /// "Na zítra": today's open slots are skipped; an every-X-days habit moves its whole series by one day.
    func postponeHabit(_ habit: Habit) {
        var moved = false
        perform(nil) { moved = $0.postponeHabitToTomorrow(habit.id, today: today) }
        show(moved ? "Na zítra – celá řada se posunula o den" : "Na zítra – dnes přeskočeno")
    }

    func addHabit(_ habit: Habit) {
        var habit = habit
        habit.sortIndex = (planner.habits.map(\.sortIndex).max() ?? -1) + 1
        perform("Návyk přidán") { $0.addHabit(habit) }
    }

    func updateHabit(_ habit: Habit) { perform("Uloženo") { $0.updateHabit(habit) } }
    func deleteHabit(_ habit: Habit) { perform("Návyk smazán") { $0.deleteHabit(habit.id) } }
    func pauseHabit(_ habit: Habit) { perform("Návyk pozastaven, historie zůstává") { $0.pauseHabit(habit.id, from: today) } }
    func resumeHabit(_ habit: Habit) { perform("Návyk znovu běží") { $0.resumeHabit(habit.id, on: today) } }

    func moveHabits(_ visible: [Habit], from source: IndexSet, to destination: Int) {
        var ordered = visible
        ordered.move(fromOffsets: source, toOffset: destination)
        let visibleIDs = Set(visible.map(\.id))
        ordered += activeHabits.filter { !visibleIDs.contains($0.id) }
        perform(nil) { p in
            for (i, habit) in ordered.enumerated() {
                if let idx = p.habits.firstIndex(where: { $0.id == habit.id }) { p.habits[idx].sortIndex = i }
            }
        }
    }

    // MARK: - Rooms, categories, settings

    func addRoom(_ room: Room) {
        var room = room
        room.sortIndex = (rooms.map(\.sortIndex).max() ?? -1) + 1
        rooms.append(room)
        save()
        show("Místnost přidána", undo: false)
    }

    func updateRoom(_ room: Room) {
        guard let i = rooms.firstIndex(where: { $0.id == room.id }) else { return }
        rooms[i] = room
        save()
    }

    /// Deletes the room; its chores go to the trash (restorable for 30 days).
    func deleteRoom(_ room: Room) {
        let taskIDs = planner.activeTasks.filter { $0.roomID == room.id }.map(\.id)
        perform(nil) { p in for id in taskIDs { try p.deleteTask(id) } }
        rooms.removeAll { $0.id == room.id }
        save()
        show("Místnost smazána, úkoly jsou v Koši", undo: false)
    }

    func moveRooms(from source: IndexSet, to destination: Int) {
        var ordered = sortedRooms.filter { !$0.isChallenge }
        ordered.move(fromOffsets: source, toOffset: destination)
        for (i, room) in ordered.enumerated() {
            if let idx = rooms.firstIndex(where: { $0.id == room.id }) { rooms[idx].sortIndex = i }
        }
        save()
    }

    func addCategory(_ category: NemoCore.Category) {
        categories.append(category)
        save()
    }

    func updateCategory(_ category: NemoCore.Category) {
        guard let i = categories.firstIndex(where: { $0.id == category.id }) else { return }
        categories[i] = category
        save()
    }

    func moveCategories(scope: NemoCore.Category.Scope, from source: IndexSet, to destination: Int) {
        var scoped = categories.filter { $0.scope == scope }
        scoped.move(fromOffsets: source, toOffset: destination)
        categories = categories.filter { $0.scope != scope } + scoped
        save()
    }

    func deleteCategory(_ category: NemoCore.Category) {
        categories.removeAll { $0.id == category.id }
        save()
    }

    func updateNotificationSettings(_ settings: NotificationSettings) {
        notificationSettings = settings
        save()
    }

    func updateMember(_ member: HouseholdMember) {
        guard let i = members.firstIndex(where: { $0.id == member.id }) else { return }
        members[i] = member
        save()
    }

    /// "Kdo jsi?": this iPhone belongs to an existing member.
    func chooseMe(_ memberID: UUID) {
        deviceMemberID = memberID
        NemoStorage.deviceMemberID = memberID
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// "Kdo jsi?": a new member joins the household and this iPhone belongs to them.
    func joinAsNewMember(name: String, emoji: String, colorHex: String) {
        let member = HouseholdMember(displayName: name, avatarEmoji: emoji, colorHex: colorHex)
        members.append(member)
        save()
        chooseMe(member.id)
    }

    // MARK: - Fair share

    /// Who should take the next chore so the work stays even (nil with one member).
    var fairShareSuggestion: FairShare.Load? {
        FairShare.suggestion(planner: planner, members: members, today: today)
    }

    /// "Za poslední měsíc: Matěj 3×, Barbora 9×."
    var fairShareExplanation: String {
        let parts = FairShare.loads(planner: planner, members: members, today: today)
            .compactMap { load in member(load.memberID).map { "\($0.displayName) \(load.done)×" } }
        return "Za poslední měsíc doma: " + parts.joined(separator: ", ")
    }

    // MARK: - Rewards

    var shells: Int { Rewards.shells(planner: planner, memberID: me.id) }
    var badges: [Badge] { Rewards.badges(planner: planner, memberID: me.id, today: today) }

    /// Badges already celebrated on this device.
    private var celebratedBadges: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "celebratedBadges") ?? [])

    /// Shows a toast for a newly earned badge (one at a time).
    private func celebrateNewBadges() {
        let earned = Set(badges.filter(\.isEarned).map(\.id))
        if celebratedBadges.isEmpty && UserDefaults.standard.stringArray(forKey: "celebratedBadges") == nil {
            // First run with rewards: what was earned before isn't news.
            celebratedBadges = earned
            UserDefaults.standard.set(Array(earned), forKey: "celebratedBadges")
            return
        }
        guard let new = badges.first(where: { $0.isEarned && !celebratedBadges.contains($0.id) }) else { return }
        celebratedBadges.insert(new.id)
        UserDefaults.standard.set(Array(celebratedBadges), forKey: "celebratedBadges")
        toast = Toast(message: "\(new.emoji) Nový odznak: \(new.title)!", canUndo: false)
    }

    // MARK: - Weekly report

    /// The last 7 days (on Monday: the week that ended yesterday).
    var weeklyReport: WeeklyReport {
        WeeklyReport.build(planner: planner, members: members, end: WeeklyReport.weekEnd(for: today))
    }

    private(set) var closedWeeklyReport = UserDefaults.standard.string(forKey: "closedWeeklyReport")

    /// On Sunday and Monday Today shows the report until it's closed.
    var showsWeeklyReport: Bool {
        AppFeature.weeklyReport.isOn && WeeklyReport.isReportDay(today) && closedWeeklyReport != weeklyReport.key
    }

    func closeWeeklyReport() {
        closedWeeklyReport = weeklyReport.key
        UserDefaults.standard.set(closedWeeklyReport, forKey: "closedWeeklyReport")
    }

    // MARK: - Seasonal chores

    /// Seasonal chores not added yet.
    var availableSeasonalChores: [SeasonalChore] {
        let existing = Set(planner.activeTasks.map { $0.title.lowercased() })
        return SeasonalChore.all.filter { !existing.contains($0.title.lowercased()) }
            .sorted { $0.nextDate(after: today) < $1.nextDate(after: today) }
    }

    func addSeasonal(_ chore: SeasonalChore, roomID: UUID? = nil, assigneeIDs: [UUID] = []) {
        let task = TaskItem(kind: .home, title: chore.title, roomID: roomID, recurrence: chore.rule(today: today),
                            assigneeIDs: assigneeIDs, isShared: true)
        addTask(task, date: chore.nextDate(after: today))
    }

    // MARK: - Seasonal challenges

    /// Challenges answered on this device ("challenge-year"), accepted or "Teď ne".
    private(set) var answeredChallenges: Set<String> =
        Set(UserDefaults.standard.stringArray(forKey: "answeredChallenges") ?? [])

    /// The seasonal challenge to offer on Today, if any.
    var seasonalChallenge: SeasonalChallenge? {
        guard AppFeature.challenges.isOn else { return nil }
        // Someone else already accepted the running challenge: offer it to join, unless I'm in.
        if let room = rooms.first(where: { $0.isActiveChallenge(on: today) }) {
            guard let key = room.challengeKey, !answeredChallenges.contains(key),
                  !SeasonalChallenge.participants(of: room, planner: planner).contains(me.id) else { return nil }
            return SeasonalChallenge.byID(room.challengeID)
        }
        return SeasonalChallenge.offer(on: today, answered: answeredChallenges,
                                existingTitles: Set(planner.activeTasks.map { $0.title.lowercased() }), rooms: rooms)
    }

    /// Who already accepted the running challenge (to show "Matěj už se přidal").
    var challengeParticipants: [HouseholdMember] {
        guard let room = rooms.first(where: { $0.isActiveChallenge(on: today) }) else { return [] }
        let ids = SeasonalChallenge.participants(of: room, planner: planner)
        return activeMembers.filter { ids.contains($0.id) }
    }

    private func answer(_ challenge: SeasonalChallenge) {
        guard let key = challenge.key(on: today) else { return }
        answeredChallenges.insert(key)
        UserDefaults.standard.set(Array(answeredChallenges), forKey: "answeredChallenges")
    }

    /// Accepting opens a temporary seasonal room (first in the list, in the season's colours)
    /// with the challenge's chores planned before the big day. It closes after the big day.
    func acceptChallenge(_ challenge: SeasonalChallenge) {
        let plan = challenge.plan(on: today)
        guard let key = challenge.key(on: today), let bigDay = challenge.activeDay(on: today) else { return }
        answer(challenge)
        // Already accepted by someone else: join them, so the chores belong to both.
        if let room = rooms.first(where: { $0.challengeKey == key }) {
            perform("\(challenge.emoji) Přidáno k výzvě: \(challenge.title)") { planner in
                try SeasonalChallenge.join(room, member: me.id, planner: &planner, today: today)
            }
            successTick += 1
            return
        }
        let room = challengeRoom(challenge, key: key, endsOn: bigDay)
        perform("\(challenge.emoji) Výzva přijata: \(challenge.title)") { planner in
            for item in plan {
                var task = TaskItem(kind: .home, title: item.chore.title, roomID: room.id,
                                    assigneeIDs: [me.id], isShared: true)
                task.createdBy = me.id
                _ = planner.addTask(task, date: item.date, lastDone: nil, actor: me.id, today: today)
            }
        }
        successTick += 1
    }

    func declineChallenge(_ challenge: SeasonalChallenge) {
        answer(challenge)
    }

    /// The challenge's room, created when missing.
    private func challengeRoom(_ challenge: SeasonalChallenge, key: String, endsOn: LocalDate) -> Room {
        if let existing = rooms.first(where: { $0.challengeKey == key }) { return existing }
        let room = Room(name: challenge.title, symbolName: challenge.symbol, colorHex: challenge.colors[0],
                        sortIndex: -1, challengeKey: key, endsOn: endsOn)
        rooms.append(room)
        return room
    }

    /// Challenge rooms whose big day has passed: leftover chores are skipped so they don't hang
    /// around as overdue (the aquarium counts that as a skip).
    func closeEndedChallenges() {
        let ended = rooms.filter { $0.isChallenge && !$0.isActiveChallenge(on: today) }.map(\.id)
        guard !ended.isEmpty else { return }
        let leftovers = planner.liveOccurrences.filter { occ in
            occ.isOpen && planner.task(occ.taskID).map { ended.contains($0.roomID ?? UUID()) } == true
        }
        guard !leftovers.isEmpty else { return }
        perform(nil) { p in for occ in leftovers { _ = try p.skip(occ.id, on: today, by: me.id) } }
    }

    /// 0.16.0: Bára wants to see the new challenge design, so her Christmas challenge starts over
    /// (once). Christmas chores already accepted move into the new Christmas room; nothing is deleted.
    /// Spices and condiments already in the household's shopping go to "Koření a dochucovadla".
    /// Not a one-time flag: it only moves exact catalogue names out of "Trvanlivé", so running it
    /// again (or on the other iPhone) changes nothing more.
    func moveSpicesToOwnAisle() {
        guard !holdSaves else { return }
        var items = shopping
        guard !ShoppingList.moveSpicesToOwnAisle(&items).isEmpty else { return }
        shopping = items
        save()
    }

    func migrateChallenges0160() {
        let flag = "challengeMigration0160"
        guard !UserDefaults.standard.bool(forKey: flag), activeMembers.contains(where: { $0.id == me.id }) else { return }
        UserDefaults.standard.set(true, forKey: flag)
        let name = ShoppingItem.key(me.displayName)
        if name.hasPrefix("bar") {
            answeredChallenges = answeredChallenges.filter { !$0.hasPrefix("christmas-") }
            UserDefaults.standard.set(Array(answeredChallenges), forKey: "answeredChallenges")
        }
        guard let christmas = SeasonalChallenge.byID("christmas"), let key = christmas.key(on: today),
              let bigDay = christmas.activeDay(on: today) else { return }
        let titles = Set(christmas.chores.map { $0.title.lowercased() })
        let accepted = planner.activeTasks.filter { titles.contains($0.title.lowercased()) }
        guard !accepted.isEmpty else { return }
        answeredChallenges.insert(key)
        UserDefaults.standard.set(Array(answeredChallenges), forKey: "answeredChallenges")
        let room = challengeRoom(christmas, key: key, endsOn: bigDay)
        perform(nil) { p in
            for var task in accepted where task.roomID != room.id {
                task.roomID = room.id
                try p.updateTask(task, today: today, by: me.id)
            }
        }
    }

    /// 0.20.5 (Barbora's wish): once on every iPhone, forget all "Teď ne" / accepted answers, so the
    /// current seasonal challenge is offered again on Today (or offered to join if someone already runs it).
    func resetChallengeAnswers0205() {
        let flag = "challengeReset0205"
        guard !UserDefaults.standard.bool(forKey: flag) else { return }
        UserDefaults.standard.set(true, forKey: flag)
        answeredChallenges = []
        UserDefaults.standard.set([String](), forKey: "answeredChallenges")
    }

    // MARK: - Smart suggestions

    /// Suggestions the user answered "Nechat" to (per task and interval), kept on this device.
    private(set) var dismissedFrequencyKeys: Set<String> =
        Set(UserDefaults.standard.stringArray(forKey: "dismissedFrequencyKeys") ?? [])

    /// Recurring tasks that keep being postponed or skipped, with a calmer interval.
    var frequencySuggestions: [FrequencySuggestion] {
        guard AppFeature.tips.isOn else { return [] }
        return FrequencyAdvisor.suggestions(planner: planner, today: today, dismissed: dismissedFrequencyKeys)
    }

    func applyFrequency(_ suggestion: FrequencySuggestion) {
        guard var task = task(suggestion.taskID) else { return }
        let start = planner.nextOpenOccurrence(of: task.id)?.effectiveDate ?? today
        task.recurrence = suggestion.suggested.rule(from: start)
        perform("\(Whimsy.cheer()) \(task.title): \(suggestion.suggested.czech.lowercased())") {
            try $0.updateTask(task, today: today, by: me.id)
        }
    }

    func dismissFrequency(_ suggestion: FrequencySuggestion) {
        dismissedFrequencyKeys.insert(suggestion.key)
        UserDefaults.standard.set(Array(dismissedFrequencyKeys), forKey: "dismissedFrequencyKeys")
    }

    // MARK: - Sharing (iCloud)

    /// The household's invitation, created the first time.
    func householdShare() async throws -> CKShare {
        guard let database else { throw CoreDataStore.SharingError.iCloudOff }
        return try await database.shareHousehold(title: household.name)
    }

    /// The existing invitation, if the household is shared (or was shared with you).
    func existingShare() -> CKShare? { database?.existingShare() }

    var cloudContainer: CKContainer? { database?.cloudContainer }

    func persist(_ share: CKShare) { database?.persist(share) }

    /// A link anyone can open to join the household.
    func invitationLink() async throws -> URL {
        guard let database else { throw CoreDataStore.SharingError.iCloudOff }
        return try await database.invitationLink(title: household.name)
    }

    func sharingFailed(_ error: Error) {
        show("Pozvánku se nepodařilo uložit: \(CoreDataStore.explain(error))", undo: false)
    }

    /// Called when someone stops sharing in the iCloud sharing screen.
    func sharingStopped(_ share: CKShare) {
        guard let database else { return }
        if database.isOwner(of: share) {
            show("Domácnost už není sdílená. Tvoje data zůstávají.", undo: false)
        } else {
            database.leaveJoinedHousehold(share)
            show("Sdílenou domácnost už nevidíš. Členem můžeš být zase přes novou pozvánku.", undo: false)
        }
    }

    /// Accepts an invitation opened from Messages, Mail or a link.
    func acceptInvite(_ metadata: CKShare.Metadata) {
        guard let database else { return }
        Task {
            do {
                try await database.accept(metadata)
                isInJoinedHousehold = true
                show("Připojeno k domácnosti \(metadata.share[CKShare.SystemFieldKey.title] as? String ?? ""). Data se stahují…",
                     undo: false)
                reloadFromDisk()
            } catch {
                show("Pozvánku se nepodařilo přijmout: \(CoreDataStore.explain(error))", undo: false)
            }
        }
    }

    // MARK: - Vacation

    /// The vacation that is planned or running now (a finished one is forgotten).
    var vacation: Vacation? {
        guard let v = notificationSettings.vacation, v.end >= today else { return nil }
        return v
    }

    func startVacation(from start: LocalDate, to end: LocalDate, movesHomeTasks: Bool, onlyMine: Bool = false) {
        let v = Vacation(start: max(start, today), end: end, movesHomeTasks: movesHomeTasks, onlyMine: onlyMine)
        notificationSettings.vacation = v
        var moved = 0
        perform(nil) { moved = $0.startVacation(v, actor: me.id) }
        let chores = moved > 0 ? " \(onlyMine ? "Tvoje domácí úkoly" : "Domácí úkoly") (\(moved)) počkají do \(CzechFormat.shortDate(v.returnDay))." : ""
        show("🏖️ Hezkou dovolenou! Návyky jsou v klidu.\(chores)", undo: false)
    }

    func endVacation() {
        guard let v = notificationSettings.vacation else { return }
        notificationSettings.vacation = nil
        perform(nil) { $0.endVacation(v, today: today, actor: me.id) }
        show("Vítej zpátky! 🐠", undo: false)
    }

    // MARK: - Shopping

    /// "mléko, bez laktózy" → the thing "mléko" with the note "bez laktózy".
    func addToShopping(_ text: String) {
        let parts = ShoppingList.splitNote(text)
        addToShopping(parts.name, note: parts.note)
    }

    func addToShopping(_ name: String, note: String) {
        let id = ShoppingList.add(name, note: note, to: &shopping, by: me.id)
        save()
        askAIForAisles([id].compactMap { $0 })
    }

    /// Several things at once, e.g. from dictation.
    func addToShopping(_ things: [(name: String, note: String)]) {
        let ids = things.compactMap { ShoppingList.add($0.name, note: $0.note, to: &shopping, by: me.id) }
        save()
        askAIForAisles(ids)
    }

    /// A list from another app (Cookidoo): amounts of things already on the list are added up.
    func importToShopping(_ lines: [ShoppingImport.Line]) {
        var ids: [UUID] = []
        for line in lines {
            let existed = shopping.contains { $0.key == ShoppingItem.key(line.name) }
            guard let id = ShoppingList.addSumming(line.name, note: line.note, to: &shopping, by: me.id) else { continue }
            ids.append(id)
            // A new thing takes the icon and aisle the AI gave it.
            if !existed, let i = shopping.firstIndex(where: { $0.id == id }) {
                if let emoji = line.emoji, !emoji.isEmpty { shopping[i].emoji = emoji }
                if let category = line.category { shopping[i].category = category }
            }
        }
        save()
        askAIForAisles(ids)
    }

    /// New things the app had no idea about (🛒 Ostatní) get their aisle and icon from Apple
    /// Intelligence or Claude, when one is available. Only the thing's name is sent.
    private func askAIForAisles(_ ids: [UUID]) {
        let unknown = shopping.filter { item in
            ids.contains(item.id) && item.timesBought == 0 && item.category == .other
                && item.emoji == GroceryCatalog.unknownEmoji
        }
        guard !unknown.isEmpty, ShoppingAIParser.isAvailable else { return }
        for item in unknown.prefix(10) {
            Task { @MainActor in
                guard let guess = await ShoppingAIParser.guessAisle(item.name),
                      let i = self.shopping.firstIndex(where: { $0.id == item.id }),
                      self.shopping[i].category == .other, self.shopping[i].emoji == GroceryCatalog.unknownEmoji
                else { return }
                self.shopping[i].category = guess.category
                self.shopping[i].emoji = guess.emoji
                self.save()
            }
        }
    }

    /// A thing of the household's own, with its own icon and aisle. If the name already exists,
    /// that item takes the new icon, aisle and note instead of making a twin.
    func addCustomShoppingItem(_ new: ShoppingItem) {
        var item = new
        item.name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !item.name.isEmpty else { return }
        item.name = item.name.prefix(1).uppercased() + item.name.dropFirst()
        item.addedAt = Date()
        item.addedBy = me.id
        if let i = shopping.firstIndex(where: { $0.key == item.key }) {
            shopping[i].emoji = item.emoji
            shopping[i].category = item.category
            shopping[i].note = item.note
            shopping[i].whenOnSale = item.whenOnSale
            if shopping[i].catalogName == nil { shopping[i].catalogName = item.catalogName }
            if item.isOnList, !shopping[i].isOnList {
                shopping[i].isOnList = true
                shopping[i].addedAt = item.addedAt
                shopping[i].addedBy = item.addedBy
            }
        } else {
            shopping.append(item)
        }
        save()
    }

    func setShoppingNote(_ note: String, for item: ShoppingItem) {
        guard let i = shopping.firstIndex(where: { $0.id == item.id }) else { return }
        shopping[i].note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        save()
    }

    func addToShopping(_ entry: GroceryCatalog.Entry) {
        if let id = ShoppingList.add(entry.name, to: &shopping, by: me.id),
           let i = shopping.firstIndex(where: { $0.id == id }), shopping[i].timesBought == 0 {
            shopping[i].emoji = entry.emoji
            shopping[i].category = entry.category
        }
        save()
    }

    func markBought(_ item: ShoppingItem) {
        guard let before = shopping.first(where: { $0.id == item.id }), before.isOnList else { return }
        ShoppingList.markBought(item.id, in: &shopping)
        save()
        show("Koupeno: \(before.name)") { [weak self] in self?.restoreShoppingItem(before) }
    }

    /// "Sundat ze seznamu": not needed after all, so it isn't counted as bought.
    func takeOffList(_ item: ShoppingItem) {
        guard let before = shopping.first(where: { $0.id == item.id }), before.isOnList else { return }
        ShoppingList.takeOff(item.id, in: &shopping)
        save()
        show("Sundáno ze seznamu: \(before.name)") { [weak self] in self?.restoreShoppingItem(before) }
    }

    /// "Zpět" after a tap by mistake: the item with its amount and sale flag, exactly as it was.
    private func restoreShoppingItem(_ item: ShoppingItem) {
        ShoppingList.restore(item, in: &shopping)
        save()
    }

    /// Bought by mistake: back on the list.
    func unmarkBought(_ item: ShoppingItem) {
        ShoppingList.unmarkBought(item.id, in: &shopping)
        save()
    }

    /// "Vyčistit koupené".
    func clearCart() {
        ShoppingList.clearCart(&shopping)
        save()
    }

    func putBack(_ item: ShoppingItem) {
        ShoppingList.putBack(item.id, in: &shopping, by: me.id)
        save()
    }

    func updateShoppingItem(_ item: ShoppingItem) {
        guard let i = shopping.firstIndex(where: { $0.id == item.id }) else { return }
        var item = item
        // Renaming a built-in thing: remember what it replaces so the original tile goes away.
        let old = shopping[i]
        if item.catalogName == nil, old.key != item.key,
           GroceryCatalog.entries.contains(where: { ShoppingItem.key($0.name) == old.key }) {
            item.catalogName = old.name
        }
        shopping[i] = item
        save()
    }

    /// Deleting a built-in thing hides it from the catalogue (it would come back otherwise);
    /// the household's own things are removed.
    func deleteShoppingItem(_ item: ShoppingItem) {
        let before = shopping.first { $0.id == item.id }
        ShoppingList.hide(name: item.name, emoji: item.emoji, category: item.category, in: &shopping)
        save()
        if let before {
            show("Smazáno z nabídky: \(before.name)") { [weak self] in self?.restoreShoppingItem(before) }
        }
    }

    /// A catalogue tile nobody has used yet: "Smazat" hides it for the whole household.
    func hideFromCatalog(_ entry: GroceryCatalog.Entry) {
        ShoppingList.hide(name: entry.name, emoji: entry.emoji, category: entry.category, in: &shopping)
        save()
    }

    /// Brings a hidden thing back to the catalogue.
    func unhide(_ item: ShoppingItem) {
        guard let i = shopping.firstIndex(where: { $0.id == item.id }) else { return }
        if shopping[i].lastBoughtAt == nil && shopping[i].catalogName == nil
            && GroceryCatalog.entries.contains(where: { ShoppingItem.key($0.name) == item.key }) {
            shopping.remove(at: i)   // never used: the plain catalogue tile is enough
        } else {
            shopping[i].hiddenFromCatalog = nil
        }
        save()
    }

    /// Everything on the list is bought at once ("Vše nakoupeno").
    func markAllBought() {
        for item in shopping where item.isOnList { ShoppingList.markBought(item.id, in: &shopping) }
        save()
    }

    // MARK: - Fish

    // MARK: - Birthdays and anniversaries

    func saveOccasion(_ occasion: Occasion) {
        var o = occasion
        o.name = o.name.trimmingCharacters(in: .whitespacesAndNewlines)
        o.giftIdea = o.giftIdea.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !o.name.isEmpty else { return }
        if let i = occasions.firstIndex(where: { $0.id == o.id }) {
            occasions[i] = o
        } else {
            o.createdBy = me.id
            occasions.append(o)
        }
        save()
        show("\(o.kind.emoji) Uloženo: \(o.name)", undo: false)
    }

    // MARK: - Days together

    /// Sets (or with nil removes) the day the couple counts from.
    func setTogetherDate(_ date: LocalDate?, for kind: TogetherDate.Kind) {
        var dates = togetherDates.filter { $0.kind != kind }
        if let date { dates.append(TogetherDate(kind: kind, date: date)) }
        togetherDates = dates.ordered
        save()
    }

    /// "Barbora a Matěj" when the household is a couple.
    var coupleNames: String? { currentState.coupleNames(deviceMemberID: deviceMemberID) }

    // MARK: - For the cleaner

    func addCleanerTask(_ title: String) {
        cleanerTasks.add(title)
        save()
    }

    /// Open → done, done → back on the list.
    func toggleCleanerTask(_ id: UUID) {
        guard let task = cleanerTasks.first(where: { $0.id == id }) else { return }
        if task.isDone { cleanerTasks.putBack(id) } else { cleanerTasks.markDone(id) }
        save()
    }

    func completeAllCleanerTasks() {
        cleanerTasks.markAllDone()
        save()
    }

    func renameCleanerTask(_ id: UUID, to title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, let i = cleanerTasks.firstIndex(where: { $0.id == id }) else { return }
        cleanerTasks[i].title = title
        save()
    }

    func deleteCleanerTask(_ id: UUID) {
        cleanerTasks.removeAll { $0.id == id }
        save()
    }

    func deleteDoneCleanerTasks() {
        cleanerTasks.removeAll(where: \.isDone)
        save()
    }

    /// Copies the open tasks as "• …" lines for a message and empties the list (her wish).
    /// "Zpět" in the toast puts them back.
    func copyCleanerList() {
        let text = cleanerTasks.copyText
        guard !text.isEmpty else { return }
        UIPasteboard.general.string = text
        copiedCleanerTasks = cleanerTasks.removeOpen()
        save()
        toast = Toast(message: "Zkopírováno, seznam je prázdný", canUndo: true)
    }

    // MARK: - Loyalty cards

    /// Shared cards plus my own private ones, in their order.
    var visibleLoyaltyCards: [LoyaltyCard] {
        loyaltyCards.filter { $0.isSharedWithHousehold || $0.addedBy == nil || $0.addedBy == me.id }
            .sorted { ($0.sortIndex, $0.name.lowercased()) < ($1.sortIndex, $1.name.lowercased()) }
    }

    func saveLoyaltyCard(_ card: LoyaltyCard) {
        var c = card
        c.name = c.name.trimmingCharacters(in: .whitespacesAndNewlines)
        c.code = c.code?.trimmingCharacters(in: .whitespacesAndNewlines)
        if c.code?.isEmpty == true { c.code = nil; c.symbology = nil }
        // The app redraws the code itself, so the photo isn't needed any more.
        if c.canDrawCode { c.photo = nil }
        guard !c.name.isEmpty else { return }
        if let i = loyaltyCards.firstIndex(where: { $0.id == c.id }) {
            loyaltyCards[i] = c
        } else {
            c.addedBy = me.id
            c.addedAt = Date()
            c.sortIndex = (loyaltyCards.map(\.sortIndex).max() ?? 0) + 1
            loyaltyCards.append(c)
        }
        save()
        show("💳 Uloženo: \(c.name)", undo: false)
    }

    func deleteLoyaltyCard(_ card: LoyaltyCard) {
        loyaltyCards.removeAll { $0.id == card.id }
        save()
    }

    // MARK: - Goals (resolutions)

    /// Shared goals plus my own private ones.
    var visibleGoals: [Goal] {
        goals.filter { $0.shared || $0.ownerID == nil || $0.ownerID == me.id }
    }

    func saveGoal(_ goal: Goal) {
        var g = goal
        g.title = g.title.trimmingCharacters(in: .whitespacesAndNewlines)
        g.unit = g.unit.trimmingCharacters(in: .whitespacesAndNewlines)
        g.milestones = g.milestones
            .map { var m = $0; m.title = m.title.trimmingCharacters(in: .whitespacesAndNewlines); return m }
            .filter { !$0.title.isEmpty }
        guard !g.title.isEmpty else { return }
        if let i = goals.firstIndex(where: { $0.id == g.id }) {
            goals[i] = g
        } else {
            g.ownerID = g.ownerID ?? me.id
            g.createdAt = Date()
            goals.append(g)
        }
        save()
        show("🎯 Uloženo: \(g.title)", undo: false)
    }

    func deleteGoal(_ goal: Goal) {
        goals.removeAll { $0.id == goal.id }
        save()
    }

    /// Quick moods picked in a notification, and a tapped notification (opens the check-in).
    func applyPendingGoalAnswers() {
        for (goalID, mood) in GoalNotification.pending {
            if let goal = goals.first(where: { $0.id == goalID }) {
                checkIn(goal, mood: mood, value: nil, note: "", milestones: goal.milestones)
            }
        }
        GoalNotification.pending = [:]
        if let id = GoalNotification.pendingOpen {
            openGoalCheckIn = goals.first { $0.id == id }
            GoalNotification.pendingOpen = nil
        }
    }

    /// Saves a check-in together with the steps ticked off in it.
    func checkIn(_ goal: Goal, mood: Int, value: Double?, note: String, milestones: [Goal.Milestone], tags: [String] = []) {
        guard let i = goals.firstIndex(where: { $0.id == goal.id }) else { return }
        let wasAchieved = goals[i].pace(on: today) == .achieved
        goals[i].milestones = milestones
        // A quick mood from a notification keeps the number reached so far.
        let keptValue = value ?? (goals[i].measure == .target ? goals[i].currentValue : nil)
        goals[i].checkIn(Goal.CheckIn(date: today, mood: mood, value: keptValue,
                                      note: note.trimmingCharacters(in: .whitespacesAndNewlines), memberID: me.id,
                                      tags: tags))
        successTick += 1
        save()
        let g = goals[i]
        if !wasAchieved && g.pace(on: today) == .achieved {
            show("🏆 Cíl splněn: \(g.title)!", undo: false)
        } else {
            show("\(Whimsy.cheer()) Check-in uložen · \(g.pace(on: today).czech)", undo: false)
        }
    }

    /// The final review: how it turned out, optionally carrying on in the next period.
    func finishGoal(_ goal: Goal, outcome: Goal.Outcome, continueNext: Bool) {
        guard let i = goals.firstIndex(where: { $0.id == goal.id }) else { return }
        goals[i].outcome = outcome
        goals[i].finishedOn = today < goals[i].endsOn ? today : nil
        if continueNext {
            var next = goals[i].continued(today: today, keepValue: goals[i].unit.lowercased() == "kč")
            next.createdAt = Date()
            goals.append(next)
        }
        successTick += 1
        save()
        show("\(outcome.emoji) \(goal.title): \(outcome.czech.lowercased())" + (continueNext ? " · pokračuje dál" : ""), undo: false)
    }

    /// Back among the active goals (a review tapped by mistake).
    func reopenGoal(_ goal: Goal) {
        guard let i = goals.firstIndex(where: { $0.id == goal.id }) else { return }
        goals[i].outcome = nil
        goals[i].finishedOn = nil
        save()
    }

    /// Ticks off a step from Today, with "Zpět".
    func completeStep(_ stepID: UUID, of goalID: UUID) {
        setStep(stepID, of: goalID, doneOn: today)
        successTick += 1
        guard let goal = goals.first(where: { $0.id == goalID }) else { return }
        show(goal.pace(on: today) == .achieved ? "🏆 Cíl splněn: \(goal.title)!" : "\(Whimsy.cheer()) Krok hotový") { [weak self] in
            self?.setStep(stepID, of: goalID, doneOn: nil)
        }
    }

    private func setStep(_ stepID: UUID, of goalID: UUID, doneOn day: LocalDate?) {
        guard let i = goals.firstIndex(where: { $0.id == goalID }),
              let j = goals[i].milestones.firstIndex(where: { $0.id == stepID }) else { return }
        goals[i].milestones[j].doneOn = day
        save()
    }

    // MARK: - Looking back at the goals

    func goalLookback(_ span: LookbackSpan) -> GoalLookback {
        GoalLookback.build(visibleGoals, span: span, today: today, memberIDs: myMemberIDs)
    }

    /// Last month or last year, until something is written there or the card is closed.
    var waitingLookback: GoalLookback? {
        GoalLookback.waiting(visibleGoals, reflections: goalReflections, closed: closedLookbacks, today: today,
                             memberIDs: myMemberIDs)
    }

    func closeLookback(_ span: LookbackSpan) {
        closedLookbacks.insert(span.key)
        UserDefaults.standard.set(closedLookbacks.sorted(), forKey: "closedGoalLookbacks")
    }

    func reflection(for span: LookbackSpan) -> String {
        goalReflections.first { $0.span == span }?.text ?? ""
    }

    /// An empty text removes it.
    func saveReflection(_ text: String, for span: LookbackSpan) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text != reflection(for: span) else { return }
        goalReflections.removeAll { $0.span == span }
        if !text.isEmpty { goalReflections.append(GoalReflection(span: span, text: text)) }
        save()
    }

    // MARK: - Preventive check-ups

    /// Everyone check-ups can be kept for: the household's members, then the extra people (Viki).
    var checkupPeople: [CheckupPersonRef] {
        activeMembers.map { CheckupPersonRef(id: $0.id, name: $0.displayName, emoji: $0.avatarEmoji, colorHex: $0.colorHex,
                                             isMember: true, isMe: $0.id == me.id) }
            + checkupPersons.map { CheckupPersonRef(id: $0.id, name: $0.name, emoji: $0.emoji, colorHex: $0.colorHex,
                                                    isMember: false, isMe: false) }
    }

    func checkupPerson(_ id: UUID) -> CheckupPersonRef? {
        if let p = checkupPeople.first(where: { $0.id == id }) { return p }
        // A member hidden as an unused duplicate still has a name.
        return member(id).map { CheckupPersonRef(id: $0.id, name: $0.displayName, emoji: $0.avatarEmoji,
                                                 colorHex: $0.colorHex, isMember: true, isMe: $0.id == me.id) }
    }

    /// The name in a reminder's title: the person's own name, the same on every iPhone of the household.
    private var checkupReminderNames: [UUID: String] {
        var names: [UUID: String] = [:]
        for m in members { names[m.id] = m.displayName }
        for p in checkupPersons { names[p.id] = p.name }
        return names
    }

    /// Adds, removes and renames the automatic reminders in Připomínky (see `Checkups.syncReminders`).
    /// The first time, Viki is offered as an extra person. Returns true when anything changed (not saved here).
    @discardableResult
    private func updateCheckupReminders() -> Bool {
        guard AppFeature.checkups.isOn, !members.isEmpty else { return false }
        var changed = false
        if !UserDefaults.standard.bool(forKey: "checkupPersonSeed0250") {
            UserDefaults.standard.set(true, forKey: "checkupPersonSeed0250")
            let hasViki = members.contains { $0.displayName.lowercased().hasPrefix("vik") }
                || checkupPersons.contains { $0.name.lowercased().hasPrefix("vik") }
            if !hasViki && checkupPersons.isEmpty {
                checkupPersons.append(CheckupPerson.seededChild(household: household.id))
                changed = true
            }
        }
        if !UserDefaults.standard.bool(forKey: "checkupTable0253") {
            UserDefaults.standard.set(true, forKey: "checkupTable0253")
            if checkups.isEmpty { fillInFamilyTable(); changed = true }
        }
        let active = members.filter { $0.status != .removed }.map(\.id)
        let recipients = checkupRecipients
        let names = checkupReminderNames
        let name: (UUID) -> String? = { names[$0] }
        let synced = Checkups.syncReminders(&checkups, planner: &planner, today: today,
                                            personName: name,
                                            assignees: { id in
                                                CheckupRecipients.members(for: id, in: recipients, active: active)
                                            },
                                            actor: me.id)
        return changed || synced
    }

    /// Barbora's existing table, entered once when nobody has any check-ups yet
    /// (stable ids: if Matěj's iPhone does it too, the records merge).
    private func fillInFamilyTable() {
        func starts(_ name: String, _ prefixes: [String]) -> Bool {
            let n = name.lowercased()
            return prefixes.contains { n.hasPrefix($0) }
        }
        func member(_ prefixes: [String]) -> UUID? { activeMembers.first { starts($0.displayName, prefixes) }?.id }
        func extra(_ prefixes: [String], _ make: () -> CheckupPerson) -> UUID {
            if let id = member(prefixes) { return id }
            if let p = checkupPersons.first(where: { starts($0.name, prefixes) }) { return p.id }
            let p = make()
            checkupPersons.append(p)
            return p.id
        }
        let matej = member(["mat"])
        let bara = member(["bár", "bar"]) ?? (me.id == matej ? nil : me.id)
        let viki = extra(["vik"]) { CheckupPerson.seededChild(household: household.id) }
        let oliver = extra(["oliver"]) { CheckupFamilyTable.oliver(household: household.id) }
        let ids: [String: UUID?] = ["bara": bara, "matej": matej, "viki": viki, "oliver": oliver]
        checkups += CheckupFamilyTable.checkups(household: household.id) { ids[$0] ?? nil }
    }

    /// Notifications only on the iPhones of the people the reminders go to.
    private func checkupNotices() -> [CheckupNotice] {
        let names = checkupReminderNames
        let mine = myMemberIDs
        let forMe = checkups.filter { c in
            let to = checkupRecipientIDs(for: c.personID)
            return to.isEmpty || !mine.isDisjoint(with: to)
        }
        return Checkups.upcomingNotices(forMe, today: today, personName: { names[$0] })
    }

    /// The NEMO users a person's check-up reminders go to (empty = everyone).
    func checkupRecipientIDs(for personID: UUID) -> [UUID] {
        CheckupRecipients.members(for: personID, in: checkupRecipients,
                                  active: members.filter { $0.status != .removed }.map(\.id))
    }

    /// Chooses who gets a person's reminders; open reminders follow right away.
    func setCheckupRecipients(_ memberIDs: [UUID], for personID: UUID) {
        checkupRecipients.removeAll { $0.id == personID }
        checkupRecipients.append(CheckupRecipients(id: personID, memberIDs: memberIDs))
        updateCheckupReminders()
        save()
    }

    func saveCheckup(_ checkup: Checkup) {
        var c = checkup
        c.title = c.title.trimmingCharacters(in: .whitespacesAndNewlines)
        c.doctor = c.doctor.trimmingCharacters(in: .whitespacesAndNewlines)
        c.note = c.note.trimmingCharacters(in: .whitespacesAndNewlines)
        c.intervalMonths = max(1, c.intervalMonths)
        guard !c.title.isEmpty else { return }
        if let i = checkups.firstIndex(where: { $0.id == c.id }) {
            checkups[i] = c
        } else {
            c.createdBy = me.id
            c.createdAt = Date()
            checkups.append(c)
        }
        updateCheckupReminders()
        save()
        show("🩺 Uloženo · další termín \(Checkups.monthText(c.nextDate))", undo: false)
    }

    /// Recorded as done: the next date moves on, the open "objednat" reminder goes away
    /// and the next one is planned.
    func markCheckupDone(_ checkup: Checkup, on day: LocalDate) {
        guard let i = checkups.firstIndex(where: { $0.id == checkup.id }) else { return }
        checkups[i].markDone(on: day)
        updateCheckupReminders()
        successTick += 1
        save()
        show("✅ Absolvováno · další termín \(Checkups.monthText(checkups[i].nextDate))", undo: false)
    }

    func deleteCheckup(_ checkup: Checkup) {
        Checkups.removeReminder(of: checkup, planner: &planner)
        checkups.removeAll { $0.id == checkup.id }
        save()
    }

    func saveCheckupPerson(_ person: CheckupPerson) {
        var p = person
        p.name = p.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !p.name.isEmpty else { return }
        if let i = checkupPersons.firstIndex(where: { $0.id == p.id }) {
            checkupPersons[i] = p
        } else {
            checkupPersons.append(p)
        }
        updateCheckupReminders()
        save()
    }

    /// Removes an extra person with their check-ups (and open reminders) and health details.
    func deleteCheckupPerson(_ person: CheckupPerson) {
        for c in checkups where c.personID == person.id { Checkups.removeReminder(of: c, planner: &planner) }
        checkups.removeAll { $0.personID == person.id }
        checkupPersons.removeAll { $0.id == person.id }
        healthInfos.removeAll { $0.id == person.id }
        checkupRecipients.removeAll { $0.id == person.id }
        save()
    }

    func healthInfo(for personID: UUID) -> HealthInfo {
        healthInfos.first { $0.id == personID } ?? HealthInfo(id: personID)
    }

    func saveHealthInfo(_ info: HealthInfo) {
        var info = info
        info.extra = info.extra.filter { !$0.label.trimmingCharacters(in: .whitespaces).isEmpty || !$0.value.trimmingCharacters(in: .whitespaces).isEmpty }
        healthInfos.removeAll { $0.id == info.id }
        if !info.isEmpty { healthInfos.append(info) }
        save()
    }

    /// "15. 9. 2026"
    nonisolated static func czechDate(_ d: LocalDate) -> String { "\(d.day). \(d.month). \(d.year)" }

    func deleteOccasion(_ occasion: Occasion) {
        occasions.removeAll { $0.id == occasion.id }
        save()
    }

    /// The gift idea goes to the shopping list (🎁, aisle Ostatní, note "pro Matěje").
    func addGiftToShopping(_ occasion: Occasion) {
        guard !occasion.giftIdea.isEmpty else { return }
        let item = ShoppingItem(name: occasion.giftIdea, emoji: "🎁", category: .other, isOnList: true,
                                note: "\(occasion.kind.czech): \(occasion.name)")
        addCustomShoppingItem(item)
        show("🎁 \(occasion.giftIdea) je v nákupu", undo: false)
    }

    /// Sends a smiling or frowning fish to someone in the household; it pops up on their iPhone.
    func sendFish(_ mood: FishNudge.Mood, to member: HouseholdMember) {
        nudges.append(FishNudge(from: me.id, to: member.id, mood: mood))
        if save() {
            show("\(mood.emoji) Rybička letí za \(member.nameInstrumental)", undo: false)
            successTick += 1
        }
    }

    /// The fish sent to you in the last two weeks, newest first.
    var fishForMe: [FishNudge] { nudges.filter { $0.to == me.id && $0.isFresh() }.sorted { $0.sentAt > $1.sentAt } }

    func renameHousehold(_ name: String) {
        household.name = name
        save()
    }

    // MARK: - Search

    /// What the search on Dnes found, by kind. Kinds whose feature is switched off are left out.
    struct SearchResults {
        var tasks: [TaskItem] = []
        var habits: [Habit] = []
        var shopping: [GroceryCatalog.Entry] = []
        var goals: [Goal] = []
        var cards: [LoyaltyCard] = []
        var occasions: [Occasion] = []
        var checkups: [Checkup] = []

        var isEmpty: Bool {
            tasks.isEmpty && habits.isEmpty && shopping.isEmpty && goals.isEmpty && cards.isEmpty
                && occasions.isEmpty && checkups.isEmpty
        }
    }

    func search(_ text: String) -> SearchResults {
        let query = text.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return SearchResults() }
        func matches(_ texts: String?...) -> Bool { texts.contains { $0?.localizedStandardContains(query) == true } }
        var found = SearchResults()
        found.tasks = planner.activeTasks.filter { matches($0.title, $0.notes, room($0.roomID)?.name) }
        found.habits = activeHabits.filter { matches($0.name) }
        if AppFeature.shopping.isOn {
            found.shopping = GroceryCatalog.suggestions(for: query, known: shopping, limit: 8)
        }
        if AppFeature.goals.isOn { found.goals = visibleGoals.filter { matches($0.title, $0.why) } }
        if AppFeature.loyaltyCards.isOn { found.cards = visibleLoyaltyCards.filter { matches($0.name) } }
        if AppFeature.occasions.isOn { found.occasions = occasions.filter { matches($0.name, $0.kind.czech, $0.giftIdea) } }
        if AppFeature.checkups.isOn {
            found.checkups = Checkups.sorted(checkups).filter { matches($0.title, $0.note, checkupPerson($0.personID)?.name) }
        }
        return found
    }
}
