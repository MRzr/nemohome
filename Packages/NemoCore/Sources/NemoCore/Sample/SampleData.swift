import Foundation

/// Realistic demo content for the prototype, previews and tests.
/// History is generated through the real `Planner` actions, so it obeys the same rules as live use.
public struct SampleData: Sendable {
    public var household: Household
    public var members: [HouseholdMember]
    public var rooms: [Room]
    public var categories: [Category]
    public var planner: Planner

    public static func make(today: LocalDate, now: Date = Date()) -> SampleData {
        var rng = SeededRandom(seed: 42)
        let me = HouseholdMember(displayName: "Barbora", avatarEmoji: "🐠", colorHex: "#F28C38", role: .owner,
                                 isCurrentUser: true)
        let partner = HouseholdMember(displayName: "Matěj", avatarEmoji: "🐳", colorHex: "#4C8BF5")
        let household = Household(name: "Náš domov", ownerMemberID: me.id)
        let rooms = Room.presets()
        func room(_ name: String) -> UUID { rooms.first { $0.name == name }!.id }

        let health = Category(name: "Zdraví", colorHex: "#7BC67E", symbolName: "heart", scope: .habit)
        let growth = Category(name: "Rozvoj", colorHex: "#A78BDA", symbolName: "book", scope: .habit)
        let care = Category(name: "Péče o sebe", colorHex: "#F28DB2", symbolName: "sparkles", scope: .habit)
        let family = Category(name: "Rodina", colorHex: "#F2A65A", symbolName: "person.2", scope: .task)
        let money = Category(name: "Finance", colorHex: "#5DA9E9", symbolName: "creditcard", scope: .task)
        let errands = Category(name: "Vyřizování", colorHex: "#8D99AE", symbolName: "phone", scope: .task)

        var planner = Planner()
        let historyStart = today.adding(days: -90)

        // MARK: Household chores, with 90 days of history.
        let chores: [(String, String, RecurrenceRule, UUID?, TimeOfDay?)] = [
            ("Vyčistit lednici", "Kuchyně", .monthly(day: .weekday(ordinal: 1, .saturday), from: historyStart), me.id, nil),
            ("Vyčistit troubu", "Kuchyně", .monthly(every: 2, day: .day(15), from: historyStart, anchor: .completion), partner.id, nil),
            ("Otřít kuchyňské skříňky", "Kuchyně", .monthly(day: .day(20), from: historyStart), nil, nil),
            ("Vyčistit kávovar", "Kuchyně", .weekly(on: [.sunday], from: historyStart), partner.id, nil),
            ("Vytřít podlahu", "Kuchyně", .weekly(on: [.tuesday, .friday], from: historyStart), me.id, nil),
            ("Vyčistit sprchový kout", "Koupelna", .weekly(on: [.thursday], from: historyStart), me.id, nil),
            ("Vyčistit pračku", "Koupelna", .monthly(day: .day(1), from: historyStart, anchor: .completion), partner.id, nil),
            ("Vyčistit odpady", "Koupelna", .monthly(day: .day(10), from: historyStart), partner.id, nil),
            ("Vydrhnout spáry", "Koupelna", .monthly(every: 3, day: .day(5), from: historyStart), nil, nil),
            ("Vyměnit povlečení", "Ložnice", .weekly(on: [.saturday], from: historyStart), me.id, nil),
            ("Vysát matraci", "Ložnice", .monthly(day: .last, from: historyStart), partner.id, nil),
            ("Uklidit šatní skříň", "Ložnice", .monthly(every: 3, day: .day(12), from: historyStart), me.id, nil),
            ("Vysát obývák", "Obývací pokoj", .weekly(on: [.monday, .thursday], from: historyStart), partner.id, nil),
            ("Zalít květiny", "Obývací pokoj", .everyDays(4, from: historyStart, anchor: .completion), me.id, TimeOfDay(19, 0)),
            ("Vynést tříděný odpad", "Chodba", .weekly(on: [.wednesday], from: historyStart), partner.id, TimeOfDay(20, 0)),
            ("Posekat trávník", "Zahrada", .everyDays(10, from: historyStart, anchor: .completion), partner.id, nil),
        ]
        for (title, roomName, rule, assignee, time) in chores {
            let task = TaskItem(kind: .home, title: title, roomID: room(roomName), dueTime: time, recurrence: rule,
                                assigneeID: assignee, isShared: true, createdAt: now.addingTimeInterval(-90 * 86_400),
                                createdBy: me.id)
            planner.addTask(task, date: rule.startDate, actor: me.id, now: now)
            simulateHistory(of: task.id, in: &planner, until: today, rng: &rng, doers: [me.id, partner.id], now: now)
        }

        // MARK: One-off reminders.
        let reminders: [(String, Int, Priority, Category, TimeOfDay?, String)] = [
            ("Objednat dítě k lékaři", 0, .high, family, TimeOfDay(9, 0), "Preventivní prohlídka, tel. 123 456 789"),
            ("Zaplatit fakturu za elektřinu", 0, .medium, money, TimeOfDay(18, 0), ""),
            ("Koupit dárek pro babičku", 1, .medium, family, nil, "Narozeniny v sobotu"),
            ("Vyřídit pojištění auta", 3, .high, money, nil, "Porovnat nabídky, smlouva končí koncem měsíce"),
            ("Zavolat na úřad", -2, .high, errands, TimeOfDay(10, 0), "Ohledně trvalého pobytu"),
            ("Vrátit knihy do knihovny", 6, .low, errands, nil, ""),
        ]
        for (title, offset, priority, category, time, notes) in reminders {
            let task = TaskItem(kind: .reminder, title: title, notes: notes, priority: priority, categoryID: category.id,
                                dueTime: time, reminderOffsets: time == nil ? [] : [0, 60],
                                createdAt: now.addingTimeInterval(-Double(5 + max(0, -offset)) * 86_400), createdBy: me.id)
            planner.addTask(task, date: today.adding(days: offset), actor: me.id, now: now)
        }
        // A few finished ones for the "Dokončené" list and statistics.
        for (title, offset) in [("Prodloužit dálniční známku", -3), ("Objednat kominíka", -8), ("Poslat fotky z dovolené", -12)] {
            let task = TaskItem(kind: .reminder, title: title, priority: .medium, categoryID: errands.id,
                                createdAt: now.addingTimeInterval(Double(offset - 3) * 86_400), createdBy: me.id)
            let day = today.adding(days: offset)
            if let occ = planner.addTask(task, date: day, actor: me.id, now: now) {
                _ = try? planner.complete(occ.id, on: day, by: me.id, now: day.at(hour: 17, minute: 30))
            }
        }
        // A recurring personal reminder.
        let rent = TaskItem(kind: .reminder, title: "Zaplatit nájem", priority: .high, categoryID: money.id,
                            dueTime: TimeOfDay(9, 0), reminderOffsets: [0, 1440],
                            recurrence: .monthly(day: .day(25), from: historyStart), createdBy: me.id)
        planner.addTask(rent, date: historyStart, actor: me.id, now: now)
        simulateHistory(of: rent.id, in: &planner, until: today, rng: &rng, doers: [me.id], now: now)

        // MARK: Habits with 60 days of history.
        let habitStart = today.adding(days: -60)
        let habits: [(Habit, Double)] = [
            (Habit(name: "Čtení 20 minut", details: "Před spaním", emoji: "📚", colorHex: "#A78BDA", categoryID: growth.id,
                   recurrence: .everyDay(from: habitStart), reminderTimes: [TimeOfDay(21, 0)], goal: "20 minut", sortIndex: 0), 0.8),
            (Habit(name: "Cvičení", details: "Jóga nebo běh", emoji: "🧘", colorHex: "#7BC67E", categoryID: health.id,
                   recurrence: .init(frequency: .timesPerWeek(3), startDate: habitStart), goal: "3× týdně", sortIndex: 1), 0.5),
            (Habit(name: "Vitamíny", emoji: "💊", colorHex: "#F2A65A", categoryID: health.id,
                   recurrence: .everyDay(from: habitStart), reminderTimes: [TimeOfDay(8, 0)], sortIndex: 2), 0.92),
            (Habit(name: "Péče o pleť", details: "Ráno a večer", emoji: "🧴", colorHex: "#F28DB2", categoryID: care.id,
                   recurrence: .everyDay(from: habitStart), timesPerDay: 2,
                   reminderTimes: [TimeOfDay(7, 30), TimeOfDay(21, 30)], sortIndex: 3), 0.75),
            (Habit(name: "Úklid pracovního stolu", emoji: "🗂️", colorHex: "#6C8EAD", categoryID: growth.id,
                   recurrence: .weekly(on: [.sunday], from: habitStart), sortIndex: 4), 0.7),
            (Habit(name: "Pít 2 litry vody", emoji: "💧", colorHex: "#5DA9E9", categoryID: health.id,
                   recurrence: .everyDay(from: habitStart), goal: "2 l", sortIndex: 5), 0.6),
        ]
        for (habit, probability) in habits {
            planner.addHabit(habit)
            for day in habitStart.through(today.adding(days: -1)) {
                let scheduled = habit.recurrence.isQuota ? rng.next() < 0.45 : RecurrenceEngine.isScheduled(day, rule: habit.recurrence)
                guard scheduled else { continue }
                let roll = rng.next()
                for slot in 0..<habit.timesPerDay {
                    if roll < probability {
                        planner.setHabit(habit.id, on: day, slot: slot, status: .done, now: day.at(hour: 20, minute: 0))
                    } else if roll < probability + 0.08 {
                        planner.setHabit(habit.id, on: day, slot: slot, status: .skipped, now: day.at(hour: 20, minute: 0))
                    }
                }
            }
        }
        // Something already done today, so the Today ring isn't empty.
        if let vitamins = planner.habits.first(where: { $0.name == "Vitamíny" }) {
            planner.setHabit(vitamins.id, on: today, status: .done, now: now)
        }
        if let skin = planner.habits.first(where: { $0.name == "Péče o pleť" }) {
            planner.setHabit(skin.id, on: today, slot: 0, status: .done, now: now)
        }

        return SampleData(household: household, members: [me, partner], rooms: rooms,
                          categories: [health, growth, care, family, money, errands], planner: planner)
    }

    /// Plays the task's occurrences forward up to yesterday: mostly done (sometimes a day late,
    /// sometimes postponed first), sometimes skipped, occasionally left overdue near today.
    static func simulateHistory(of taskID: UUID, in planner: inout Planner, until today: LocalDate,
                                rng: inout SeededRandom, doers: [UUID], now: Date) {
        var guardCount = 0
        while guardCount < 200, let open = planner.nextOpenOccurrence(of: taskID), open.effectiveDate < today {
            guardCount += 1
            let roll = rng.next()
            let doer = doers[Int(rng.next() * Double(doers.count)) % doers.count]
            let daysLeft = open.effectiveDate.days(until: today)
            if daysLeft <= 3 && roll > 0.85 {
                break // leave it overdue
            } else if roll < 0.08 {
                _ = try? planner.skip(open.id, on: open.effectiveDate, by: doer, now: open.effectiveDate.at(hour: 18, minute: 0))
            } else if roll < 0.18 && daysLeft > 2 {
                let to = open.effectiveDate.adding(days: 1 + Int(rng.next() * 2))
                try? planner.postpone(open.id, to: to, by: doer, now: open.effectiveDate.at(hour: 20, minute: 0))
            } else {
                let late = roll > 0.9 ? 1 : 0
                let day = min(open.effectiveDate.adding(days: late), today.adding(days: -1))
                _ = try? planner.complete(open.id, on: day, by: doer, now: day.at(hour: 17, minute: Int(rng.next() * 59)))
            }
        }
    }
}

/// Small deterministic generator so the demo data looks the same on every launch.
struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }
}
