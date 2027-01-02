import Foundation

/// A local notification to schedule.
public struct PlannedNotification: Hashable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var body: String
    public var day: LocalDate
    public var time: TimeOfDay
    /// Groups notifications in Notification Center.
    public var thread: String
    /// A goal's check-in: the notification offers quick moods and opens the check-in.
    public var goalID: UUID? = nil
}

/// Works out which notifications the coming days need: the morning summary and the evening
/// habit reminder, inside the quiet hours and the daily limit from Settings.
public enum NotificationPlanner {
    public static let defaultEveningHabitTime = TimeOfDay(20, 0)
    public static let weeklyReportTime = TimeOfDay(19, 0)
    public static let goalCheckInTime = TimeOfDay(18, 0)

    public static func plan(planner: Planner, settings: NotificationSettings, today: LocalDate, now: TimeOfDay,
                            memberID: UUID?, shopping: [ShoppingItem] = [], occasions: [Occasion] = [],
                            weeklyReport: Bool = true, goals: [Goal] = [], checkups: [CheckupNotice] = [],
                            days: Int = 7) -> [PlannedNotification] {
        var result: [PlannedNotification] = []
        for offset in 0..<max(1, days) {
            let day = today.adding(days: offset)
            // On vacation: no summaries, no habit nudges.
            if settings.vacation?.contains(day) == true { continue }
            var forDay: [PlannedNotification] = []

            if settings.morningSummaryEnabled {
                if let message = MorningMessage.build(planner: planner, today: day, memberID: memberID,
                                                      shopping: shopping, content: settings.morning) {
                    forDay.append(PlannedNotification(id: "nemo-plan-morning-\(day)", title: message.title, body: message.body,
                                                      day: day, time: settings.morningSummaryTime, thread: "summary"))
                }
            }

            // Birthdays and anniversaries: a week ahead (time for a gift) and on the day.
            for occasion in occasions {
                for (ahead, when) in [(7, "Za týden"), (0, "Dnes")] where occasion.next(after: day.adding(days: ahead)) == day.adding(days: ahead) {
                    let date = day.adding(days: ahead)
                    var body = occasion.sentence(when: when, on: date) + "."
                    if ahead > 0 && !occasion.giftIdea.isEmpty { body += " Nápad na dárek: \(occasion.giftIdea)." }
                    forDay.append(PlannedNotification(id: "nemo-plan-occasion-\(occasion.id)-\(day)-\(ahead)",
                                                      title: "\(occasion.kind.emoji) \(occasion.kind.czech)", body: body,
                                                      day: day, time: settings.morningSummaryTime, thread: "occasions"))
                }
            }

            if settings.habitReminders {
                let evening = planner.habits.filter { habit in
                    guard habit.timing != .morning, let due = planner.habitDay(habit, today: day) else { return false }
                    let status = HabitStats.status(of: habit, on: due, today: day, completions: planner.habitCompletions)
                    return status == .pending || status == .partial || status == .missed
                }
                if !evening.isEmpty {
                    let names = Czech.list(evening.map(\.name))
                    forDay.append(PlannedNotification(id: "nemo-plan-evening-\(day)", title: "Večerní návyky 🌙",
                                                      body: "Ještě tě čeká: \(names).", day: day,
                                                      time: settings.eveningHabitTime, thread: "habits"))
                }
            }

            // Goals: one gentle question on the day a check-in (or the final review) comes due.
            let goalsToday = goals.filter { goal in
                !goal.isFinished && day >= goal.startsOn
                    && (goal.nextCheckIn == day || goal.endsOn.adding(days: 1) == day)
                    && !(goal.lastCheckIn.map { $0.date >= day } ?? false)
            }
            // One per goal, so it can be answered right from the notification.
            for goal in goalsToday {
                let review = goal.endsOn < day
                forDay.append(PlannedNotification(
                    id: "nemo-plan-goal-\(goal.id)-\(day)",
                    title: review ? "🏁 Čas vyhodnotit cíl" : "🎯 Čas na check-in",
                    body: review ? "Jak dopadl cíl „\(goal.title)“?"
                                 : "Jak jde „\(goal.title)“? Podrž a vyber, nebo klepni pro celý check-in.",
                    day: day, time: goalCheckInTime, thread: "goals", goalID: review ? nil : goal.id))
            }

            if weeklyReport && settings.morningSummaryEnabled && day.weekday == .sunday {
                forDay.append(PlannedNotification(id: "nemo-plan-weekly-\(day)", title: "Týden s Nemem 🐠",
                                                  body: "Podívej se, jak se ti tento týden dařilo, a na jeden tip na příští.",
                                                  day: day, time: weeklyReportTime, thread: "summary"))
            }

            forDay = forDay
                .filter { !isQuiet($0.time, settings: settings) }
                .filter { offset > 0 || $0.time > now }
                .sorted { $0.time < $1.time }
            result += forDay.prefix(max(0, settings.maxPerDay))
        }
        // Preventive check-ups: on the day the reminder to book one comes. Planned further ahead
        // than a week, so it comes even when the app isn't opened for a while (outside the daily limit).
        for notice in checkups where settings.vacation?.contains(notice.day) != true {
            let time = isQuiet(settings.morningSummaryTime, settings: settings) ? TimeOfDay(9, 0) : settings.morningSummaryTime
            guard notice.day > today || time > now else { continue }
            result.append(PlannedNotification(id: "nemo-plan-checkup-\(notice.id)-\(notice.day)", title: "🩺 Preventivní prohlídka",
                                              body: notice.text, day: notice.day, time: time, thread: "checkups"))
        }
        if settings.taskReminders {
            result += timed(planner: planner, today: today, now: now, memberID: memberID)
        }
        return result
    }

    /// Reminders with a time of day ("zavolat doktorovi ve 14:00"). She set the time herself, so they
    /// ring even in the quiet hours, on vacation and over the daily limit. Planned two months ahead;
    /// the nearest ones win, because iOS keeps only 64 planned notifications.
    static func timed(planner: Planner, today: LocalDate, now: TimeOfDay, memberID: UUID?,
                      days: Int = 60, limit: Int = 25) -> [PlannedNotification] {
        var result: [PlannedNotification] = []
        for occ in planner.liveOccurrences where occ.isOpen && !occ.isUndated
            && occ.effectiveDate >= today && occ.effectiveDate <= today.adding(days: days) {
            guard let task = planner.task(occ.taskID), task.kind == .reminder,
                  let time = occ.overrideTime ?? task.dueTime else { continue }
            if !task.assigneeIDs.isEmpty, let memberID, !task.isAssigned(to: memberID) { continue }
            let before = max(0, task.reminderOffsets.max() ?? 0)
            var minutes = time.hour * 60 + time.minute - before
            var day = occ.effectiveDate
            while minutes < 0 {
                minutes += 24 * 60
                day = day.adding(days: -1)
            }
            let at = TimeOfDay(minutes / 60, minutes % 60)
            guard day > today || (day == today && at > now) else { continue }
            let when = day == occ.effectiveDate ? time.czechAt.prefix(1).uppercased() + time.czechAt.dropFirst() : "Zítra \(time.czechAt)"
            let body = before == 0 ? (task.notes.isEmpty ? "Teď je ten čas." : task.notes)
                : when + (task.notes.isEmpty ? "" : " · " + task.notes)
            result.append(PlannedNotification(id: "nemo-plan-time-\(occ.id)", title: "📝 \(occ.overrideTitle ?? task.title)",
                                              body: body, day: day, time: at, thread: "reminders"))
        }
        return Array(result.sorted { ($0.day, $0.time) < ($1.day, $1.time) }.prefix(limit))
    }

    /// True inside the quiet hours (which may wrap past midnight, e.g. 22:00–7:00).
    /// The end time itself is allowed, so a 7:00 summary with quiet hours until 7:00 still comes.
    public static func isQuiet(_ time: TimeOfDay, settings: NotificationSettings) -> Bool {
        let start = settings.quietHoursStart, end = settings.quietHoursEnd
        if start == end { return false }
        if start < end { return time >= start && time < end }
        return time >= start || time < end
    }
}

/// What changed in the shared household since the last look, worded for a notification.
public enum HouseholdNews {
    public struct Item: Hashable, Sendable {
        public var title: String
        public var body: String
        /// Shown without a sound (e.g. someone added something to the shopping list).
        public var quiet: Bool = false
    }

    public static func items(old: NemoState, new: NemoState, me: UUID?, settings: NotificationSettings) -> [Item] {
        var items: [Item] = []
        let people = Dictionary(new.members.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let names = people.mapValues(\.displayName)
        let oldOccs = Dictionary(uniqueKeysWithValues: old.planner.occurrences.map { ($0.id, $0) })

        if settings.sharedChanges {
            for occ in new.planner.occurrences where occ.status == .done {
                guard let before = oldOccs[occ.id], before.status != .done,
                      let who = occ.closedBy, who != me, let person = people[who],
                      let task = new.planner.task(occ.taskID), task.kind == .home || task.isShared else { continue }
                items.append(Item(title: "✅ \(occ.overrideTitle ?? task.title)", body: "Hotovo, \(person.past("postaral")) se \(person.displayName)."))
            }
        }

        // Fish someone sent you: always, they're meant to be seen.
        if let me {
            let known = Set(old.nudges.map(\.id))
            for nudge in new.nudges where nudge.to == me && nudge.from != me && !known.contains(nudge.id) && nudge.isFresh() {
                let name = names[nudge.from] ?? "Někdo z domácnosti"
                items.append(Item(title: "🐠 \(nudge.mood.czechName) \(nudge.mood.emoji)",
                                  body: "\(name) ti posílá \(nudge.mood.czechAccusative)."))
            }
        }

        // Someone else added things to the shared shopping list: one quiet note per person.
        if settings.shoppingAdds, let me {
            let before = Dictionary(old.shopping.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            var added: [UUID: [String]] = [:]
            for item in new.shopping where item.isOnList {
                guard let who = item.addedBy, who != me, Date().timeIntervalSince(item.addedAt) < 6 * 3600 else { continue }
                if let was = before[item.id], was.isOnList { continue }
                added[who, default: []].append(item.name)
            }
            for (who, things) in added.sorted(by: { $0.key.uuidString < $1.key.uuidString }) {
                let name = names[who] ?? "Někdo z domácnosti"
                items.append(Item(title: "🛒 Nákupní seznam", body: "\(name) přidává: " + Czech.list(things) + ".", quiet: true))
            }
        }

        if settings.assignments, let me {
            let oldTasks = Dictionary(uniqueKeysWithValues: old.planner.tasks.map { ($0.id, $0) })
            for task in new.planner.activeTasks where task.isAssigned(to: me) && task.createdBy != me {
                if let before = oldTasks[task.id], before.isAssigned(to: me) { continue }
                let from = task.createdBy.flatMap { people[$0] }
                items.append(Item(title: "📌 Nový úkol pro tebe", body: task.title + (from.map { " (\($0.past("přidal")) \($0.displayName))" } ?? "")))
            }
        }
        return items
    }
}
