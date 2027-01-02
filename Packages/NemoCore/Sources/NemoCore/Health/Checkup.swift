import Foundation

/// Someone whose preventive check-ups the household keeps an eye on and who isn't a household
/// member with their own iPhone (a child, a grandparent). Household members are people here
/// too, under their member id; only these extra people are stored. Shared with the household.
public struct CheckupPerson: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var emoji: String
    public var colorHex: String

    public init(id: UUID = UUID(), name: String, emoji: String = "🧒", colorHex: String = "#F28DB2") {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.colorHex = colorHex
    }

    /// The default extra person ("Viki"). Its id is the same on every iPhone of the household,
    /// so two phones adding it at once end up with one Viki, not two.
    public static func seededChild(household: UUID) -> CheckupPerson {
        CheckupPerson(id: StableID.make(from: "checkup-person|viki|\(household.uuidString)"), name: "Viki", emoji: "👧")
    }
}

/// Which NEMO users get a person's check-up reminders (in their Připomínky and as notifications).
/// `id` is the person's id. Without a record: a household member gets their own, the reminders
/// for anyone else (a child) go to everyone. Shared with the household.
public struct CheckupRecipients: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    /// Household members' ids. Empty = everyone in the household.
    public var memberIDs: [UUID]

    public init(id: UUID, memberIDs: [UUID]) {
        self.id = id
        self.memberIDs = memberIDs
    }

    /// The members a person's reminders go to (empty = everyone).
    /// `active`: who is in the household now. A reminder must not go only to someone who no longer is,
    /// because then nobody would see it.
    public static func members(for personID: UUID, in all: [CheckupRecipients], active: [UUID]) -> [UUID] {
        if let set = all.first(where: { $0.id == personID }) { return set.memberIDs.filter(active.contains) }
        return active.contains(personID) ? [personID] : []
    }
}

/// Important health details of one person: blood type, birth number, insurance… Never shared
/// with the household (private record); `id` is the person's id.
public struct HealthInfo: Identifiable, Codable, Hashable, Sendable {
    public struct Field: Identifiable, Codable, Hashable, Sendable {
        public var id: UUID
        public var label: String
        public var value: String
        public init(id: UUID = UUID(), label: String, value: String) {
            self.id = id
            self.label = label
            self.value = value
        }
    }

    public var id: UUID
    public var bloodType: String
    public var birthNumber: String
    public var insurance: String
    public var insuranceNumber: String
    public var allergies: String
    public var medications: String
    public var conditions: String
    public var emergencyContact: String
    /// Anything else ("Očkovací průkaz: v šuplíku", "Brýle: −1,5").
    public var extra: [Field]

    public init(id: UUID, bloodType: String = "", birthNumber: String = "", insurance: String = "",
                insuranceNumber: String = "", allergies: String = "", medications: String = "", conditions: String = "",
                emergencyContact: String = "", extra: [Field] = []) {
        self.id = id
        self.bloodType = bloodType
        self.birthNumber = birthNumber
        self.insurance = insurance
        self.insuranceNumber = insuranceNumber
        self.allergies = allergies
        self.medications = medications
        self.conditions = conditions
        self.emergencyContact = emergencyContact
        self.extra = extra
    }

    /// Filled-in details as (label, value), in the order they are shown.
    public var filled: [(label: String, value: String)] {
        let fixed: [(String, String)] = [
            ("Krevní skupina", bloodType), ("Rodné číslo", birthNumber), ("Pojišťovna", insurance),
            ("Číslo pojištěnce", insuranceNumber), ("Alergie", allergies), ("Léky", medications),
            ("Diagnózy", conditions), ("Kontakt v nouzi", emergencyContact),
        ]
        return (fixed + extra.map { ($0.label, $0.value) })
            .map { ($0.0.trimmingCharacters(in: .whitespacesAndNewlines), $0.1.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.1.isEmpty }
            .map { (label: $0.0.isEmpty ? "Poznámka" : $0.0, value: $0.1) }
    }

    public var isEmpty: Bool { filled.isEmpty }

    public static let bloodTypes = ["0+", "0−", "A+", "A−", "B+", "B−", "AB+", "AB−"]
    public static let insurers = ["VZP (111)", "VoZP (201)", "ČPZP (205)", "OZP (207)", "ZPŠ (209)", "ZPMV (211)", "RBP (213)"]
}

/// A regular preventive check-up of one person ("Viki – dentální hygiena every 6 months").
/// Shared with the household.
public struct Checkup: Identifiable, Codable, Hashable, Sendable {
    public enum Status: String, Sendable {
        case ok, soon, overdue

        public var czech: String {
            switch self {
            case .ok: "V pořádku"
            case .soon: "Blíží se"
            case .overdue: "Po termínu"
            }
        }

        public var emoji: String {
            switch self {
            case .ok: "🟢"
            case .soon: "🟠"
            case .overdue: "🔴"
            }
        }
    }

    public var id: UUID
    /// A household member's id or a `CheckupPerson`'s id.
    public var personID: UUID
    /// "Zubař", "Pediatr", "MUDr. Nováková"…
    public var doctor: String
    /// "Preventivní prohlídka", "Dentální hygiena", "Očkování"…
    public var title: String
    /// The last time it was done.
    public var lastDate: LocalDate
    /// How often, in months (a year = 12).
    public var intervalMonths: Int
    public var note: String
    /// Earlier visits (newest last), kept when a new one is recorded.
    public var history: [LocalDate]
    /// The reminder in Připomínky made for the current next date, and that date.
    /// When the next date changes, the old reminder is taken away and a new one comes.
    public var reminderTaskID: UUID?
    public var remindedFor: LocalDate?
    public var createdAt: Date
    public var createdBy: UUID?

    public init(id: UUID = UUID(), personID: UUID, doctor: String = "", title: String, lastDate: LocalDate,
                intervalMonths: Int = 12, note: String = "", history: [LocalDate] = [], reminderTaskID: UUID? = nil,
                remindedFor: LocalDate? = nil, createdAt: Date = Date(), createdBy: UUID? = nil) {
        self.id = id
        self.personID = personID
        self.doctor = doctor
        self.title = title
        self.lastDate = lastDate
        self.intervalMonths = intervalMonths
        self.note = note
        self.history = history
        self.reminderTaskID = reminderTaskID
        self.remindedFor = remindedFor
        self.createdAt = createdAt
        self.createdBy = createdBy
    }

    /// Check-ups are kept to the month ("12/2025"): the last visit's month plus the interval,
    /// as the first day of that month (12/2025 + 6 = 6/2026). No month-end or leap-year surprises.
    public var nextDate: LocalDate { lastDate.startOfMonth.adding(months: max(1, intervalMonths)) }

    /// The month before the next one: the reminder to book it goes to Připomínky on its first day.
    public var reminderDate: LocalDate { nextDate.adding(months: -1) }

    /// Green while the next month is further than next month, orange in this or next month,
    /// red once the month it was due has passed.
    public func status(today: LocalDate) -> Status {
        let thisMonth = today.startOfMonth
        if nextDate < thisMonth { return .overdue }
        if !(thisMonth.adding(months: 1) < nextDate) { return .soon }
        return .ok
    }

    /// Recorded as done in `day`'s month: the next date and its reminder move on from it.
    public mutating func markDone(on day: LocalDate) {
        let day = day.startOfMonth
        lastDate = lastDate.startOfMonth
        if day == lastDate { return }
        if lastDate < day {
            history.append(lastDate)
            lastDate = day
        } else if !history.contains(day) {
            // An older visit entered afterwards only goes into the history.
            history.append(day)
            history.sort()
        }
    }

    /// "6 měsíců", "Každý rok", "2 roky".
    public var intervalText: String { Checkups.intervalText(intervalMonths) }
}

public enum Checkups {
    public static let presetIntervals = [6, 12, 24, 36]

    /// One name for the doctor or the check-up ("Zubař", "Dentální hygiena", "Očkování").
    public static let nameSuggestions = ["Praktický lékař", "Pediatr", "Zubař", "Dentální hygiena", "Gynekologie",
                                         "Kožní", "Oční", "Očkování", "Botox", "Urolog", "Kardiolog", "ORL"]

    /// The interval a new check-up of this name usually has (months).
    public static func suggestedInterval(for name: String) -> Int? {
        switch name.trimmingCharacters(in: .whitespaces).lowercased() {
        case "praktický lékař", "oční", "urolog", "kožní": 24
        case "pediatr", "gynekologie", "kardiolog", "orl": 12
        case "zubař", "dentální hygiena", "botox": 6
        default: nil
        }
    }

    /// "12/2025"
    public static func monthText(_ d: LocalDate) -> String { "\(d.month)/\(d.year)" }

    /// "každých 6 měsíců" style text, without "každých": "6 měsíců", "1 rok", "2 roky", "18 měsíců".
    public static func intervalText(_ months: Int) -> String {
        if months % 12 == 0 { return Czech.count(months / 12, "rok", "roky", "let") }
        return Czech.count(months, "měsíc", "měsíce", "měsíců")
    }

    /// "Viki – objednat dentální hygienu", "Matěj – objednat prohlídku u zubaře", "Bára – objednat prohlídku na oční".
    public static func reminderTitle(person: String, checkup: Checkup) -> String {
        let name = checkup.title.trimmingCharacters(in: .whitespacesAndNewlines)
        var text = "\(person) – objednat "
            + (knownDoctor(name).map { "prohlídku " + $0 } ?? accusative(name))
        let doctor = checkup.doctor.trimmingCharacters(in: .whitespacesAndNewlines)
        if !doctor.isEmpty, !checkup.title.localizedCaseInsensitiveContains(doctor),
           !doctor.localizedCaseInsensitiveContains(checkup.title.trimmingCharacters(in: .whitespaces)) {
            text += " " + atDoctor(doctor)
        }
        return text
    }

    /// The check-up's name after "objednat": "Dentální hygiena" → "dentální hygienu",
    /// "Gynekologická prohlídka" → "gynekologickou prohlídku", "Kontrola znamének" → "kontrolu znamének".
    /// Words up to the first feminine noun change; the rest (a genitive) stays.
    public static func accusative(_ title: String) -> String {
        let words = title.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ").map(String.init)
        guard !words.isEmpty else { return "" }
        var result: [String] = []
        var done = false
        for (i, word) in words.enumerated() {
            var w = word
            // Keep abbreviations (ORL, EKG) as they are; other words start lowercase.
            if i == 0, w.count > 1, w != w.uppercased() { w = w.prefix(1).lowercased() + w.dropFirst() }
            if !done {
                if w.hasSuffix("á") {
                    w = String(w.dropLast()) + "ou"
                } else if w.hasSuffix("a"), w.count > 2 {
                    w = String(w.dropLast()) + "u"
                    done = true
                } else if w.hasSuffix("ie"), w.count > 3 {
                    // Mamografie → mamografii
                    w = String(w.dropLast()) + "i"
                    done = true
                } else if !(w.hasSuffix("í") || w.hasSuffix("ý") || w.hasSuffix("é")) {
                    done = true
                }
            }
            result.append(w)
        }
        return result.joined(separator: " ")
    }

    /// "u zubaře", "u pediatra", "na oční", or "(MUDr. Nováková)" for a name.
    public static func atDoctor(_ doctor: String) -> String {
        knownDoctor(doctor) ?? "(\(doctor))"
    }

    /// "u zubaře" for a doctor or department the app knows, else nil.
    public static func knownDoctor(_ doctor: String) -> String? {
        let known: [String: String] = [
            "praktický lékař": "u praktického lékaře", "praktik": "u praktického lékaře",
            "pediatr": "u pediatra", "zubař": "u zubaře", "zubařka": "u zubařky", "stomatolog": "u stomatologa",
            "gynekolog": "u gynekologa", "gynekoložka": "u gynekoložky", "oční": "na oční", "oční lékař": "u očního lékaře",
            "dermatolog": "u dermatologa", "kožní": "na kožní", "urolog": "u urologa", "kardiolog": "u kardiologa",
            "ortoped": "u ortopeda", "orl": "na ORL", "alergolog": "u alergologa", "neurolog": "u neurologa",
            "gynekologie": "na gynekologii", "kožní lékař": "u kožního lékaře", "dermatologie": "na dermatologii",
            "oční lékařka": "u oční lékařky", "praktická lékařka": "u praktické lékařky", "pediatrie": "na pediatrii",
        ]
        return known[doctor.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()]
    }

    /// Sorted for the overview: overdue first, then the soonest next date.
    public static func sorted(_ checkups: [Checkup]) -> [Checkup] {
        checkups.sorted { ($0.nextDate, $0.title, $0.id.uuidString) < ($1.nextDate, $1.title, $1.id.uuidString) }
    }

    /// The reminder's stable id: the same on every iPhone for the same check-up and next date,
    /// so two phones creating it offline merge into one reminder.
    public static func reminderID(for checkup: Checkup) -> UUID {
        StableID.make(from: "checkup-reminder|\(checkup.id.uuidString)|\(checkup.nextDate)")
    }

    /// Keeps the automatic reminders in Připomínky in step with the check-ups:
    /// - from a month before the next date (or later, if the app wasn't opened that day) a reminder
    ///   "Viki – objednat dentální hygienu" is added, once per next date;
    /// - when the next date moves (new visit, other date or interval), an old reminder still open is removed;
    /// - an open reminder follows a renamed check-up or person;
    /// - a check-up that is overdue (its month has passed and no visit was recorded) is reminded again: a
    ///   reminder ticked off or deleted comes back at the start of the next month, until the visit is recorded.
    /// Ticking the reminder off doesn't record the visit. Before the due month passes it isn't added again.
    /// Returns true when anything changed.
    @discardableResult
    public static func syncReminders(_ checkups: inout [Checkup], planner: inout Planner, today: LocalDate,
                                     personName: (UUID) -> String?, assignees: (UUID) -> [UUID],
                                     actor: UUID?, now: Date = Date()) -> Bool {
        var changed = false
        for i in checkups.indices {
            var c = checkups[i]
            let due = c.nextDate
            guard let name = personName(c.personID) else { continue }
            let title = reminderTitle(person: name, checkup: c)

            // The next date moved on: the old reminder isn't needed any more.
            if c.remindedFor != nil, c.remindedFor != due {
                if let old = c.reminderTaskID { removeIfOpen(old, planner: &planner, now: now) }
                c.reminderTaskID = nil
                c.remindedFor = nil
            }

            // Already reminded, but the reminder itself never arrived on this iPhone or was lost
            // (another iPhone's copy of the check-up says "reminded" without the task): add it again.
            if c.remindedFor == due, planner.task(c.reminderTaskID ?? reminderID(for: c)) == nil {
                c.remindedFor = nil
                c.reminderTaskID = nil
            }

            if c.remindedFor == nil, !(today < c.reminderDate) {
                let id = reminderID(for: c)
                if planner.task(id) == nil {
                    let task = TaskItem(id: id, kind: .reminder, title: title,
                                        notes: "Preventivní prohlídka · termín \(monthText(due))",
                                        assigneeIDs: assignees(c.personID), isShared: true,
                                        createdAt: now, createdBy: actor)
                    planner.addTask(task, date: nil, actor: actor, now: now, today: today)
                    changed = true
                } else if planner.task(id)?.isDeleted == true, planner.nextOpenOccurrence(of: id) != nil {
                    // The same next date again (an interval changed back): the reminder we took away returns.
                    try? planner.restoreTask(id)
                    changed = true
                }
                c.reminderTaskID = id
                c.remindedFor = due
            } else if let id = c.reminderTaskID, c.remindedFor == due, var task = planner.task(id), !task.isDeleted,
                      planner.nextOpenOccurrence(of: id) != nil,
                      task.title != title || Set(task.assigneeIDs) != Set(assignees(c.personID)) {
                // An open reminder follows a renamed check-up and changed recipients.
                task.title = title
                task.assigneeIDs = assignees(c.personID)
                try? planner.updateTask(task, today: today, by: actor, now: now)
                changed = true
            }

            if c.remindedFor == due, c.status(today: today) == .overdue, let last = c.reminderTaskID,
               let closed = closedDay(last, planner: planner), closed < today.startOfMonth {
                // Same id on every iPhone for the same month, like the first reminder.
                let id = StableID.make(from: "checkup-reminder|\(c.id.uuidString)|\(due)|\(today.startOfMonth)")
                if planner.task(id) == nil {
                    let task = TaskItem(id: id, kind: .reminder, title: title,
                                        notes: "Preventivní prohlídka · termín byl \(monthText(due))",
                                        assigneeIDs: assignees(c.personID), isShared: true,
                                        createdAt: now, createdBy: actor)
                    planner.addTask(task, date: nil, actor: actor, now: now, today: today)
                    changed = true
                }
                c.reminderTaskID = id
            }

            if c != checkups[i] {
                checkups[i] = c
                changed = true
            }
        }
        return changed
    }

    /// A deleted check-up takes its reminder along if it is still open (a ticked-off one stays in the history).
    public static func removeReminder(of checkup: Checkup, planner: inout Planner, now: Date = Date()) {
        if let id = checkup.reminderTaskID { removeIfOpen(id, planner: &planner, now: now) }
    }

    /// The day a reminder was ticked off, skipped or deleted; nil while it is open.
    private static func closedDay(_ taskID: UUID, planner: Planner) -> LocalDate? {
        guard let task = planner.task(taskID) else { return nil }
        if let deleted = task.deletedAt { return LocalDate(date: deleted) }
        guard planner.nextOpenOccurrence(of: taskID) == nil else { return nil }
        return planner.occurrences.filter { $0.taskID == taskID }.compactMap(\.closedAt).max().map { LocalDate(date: $0) }
    }

    private static func removeIfOpen(_ taskID: UUID, planner: inout Planner, now: Date) {
        guard let task = planner.task(taskID), !task.isDeleted, planner.nextOpenOccurrence(of: taskID) != nil else { return }
        try? planner.deleteTask(taskID, now: now)
    }

    /// Notifications for reminders still to come: on the reminder day, up to `days` ahead.
    public static func upcomingNotices(_ checkups: [Checkup], today: LocalDate, days: Int = 45,
                                       personName: (UUID) -> String?) -> [CheckupNotice] {
        checkups.compactMap { c -> CheckupNotice? in
            guard c.remindedFor != c.nextDate, let name = personName(c.personID) else { return nil }
            let day = max(c.reminderDate, today)
            guard today.days(until: day) <= days else { return nil }
            let due = c.nextDate
            return CheckupNotice(id: c.id, day: day,
                                 text: reminderTitle(person: name, checkup: c) + ". Termín: \(monthText(due)).")
        }
        .sorted { $0.day < $1.day }
    }
}

/// A local notification for a check-up reminder (planned by `NotificationPlanner`).
public struct CheckupNotice: Hashable, Sendable {
    public var id: UUID
    public var day: LocalDate
    public var text: String

    public init(id: UUID, day: LocalDate, text: String) {
        self.id = id
        self.day = day
        self.text = text
    }
}

/// Barbora's own check-up table ("PREVENTIVKA"), entered once on first start of 0.25.3.
/// Ids are stable, so two iPhones of the household filling it in end up with the same records.
public enum CheckupFamilyTable {
    /// (person key, name, months interval, last visit as month/year)
    struct Row {
        let person: String
        let name: String
        let months: Int
        let month: Int
        let year: Int
    }

    static let rows: [Row] = [
        Row(person: "bara", name: "Praktický lékař", months: 24, month: 12, year: 2025),
        Row(person: "matej", name: "Praktický lékař", months: 24, month: 10, year: 2026),
        Row(person: "viki", name: "Praktický lékař", months: 36, month: 4, year: 2025),
        Row(person: "oliver", name: "Praktický lékař", months: 18, month: 10, year: 2025),
        Row(person: "bara", name: "Zubař", months: 6, month: 12, year: 2026),
        Row(person: "matej", name: "Zubař", months: 6, month: 7, year: 2026),
        Row(person: "viki", name: "Zubař", months: 6, month: 11, year: 2026),
        Row(person: "oliver", name: "Zubař", months: 6, month: 8, year: 2026),
        Row(person: "bara", name: "Dentální hygiena", months: 6, month: 12, year: 2026),
        Row(person: "matej", name: "Dentální hygiena", months: 6, month: 10, year: 2026),
        Row(person: "viki", name: "Dentální hygiena", months: 6, month: 11, year: 2026),
        Row(person: "bara", name: "Gynekologie", months: 12, month: 5, year: 2025),
        Row(person: "bara", name: "Oční", months: 24, month: 12, year: 2025),
        Row(person: "oliver", name: "Oční", months: 12, month: 5, year: 2026),
        Row(person: "bara", name: "Botox", months: 6, month: 9, year: 2026),
    ]

    public static func oliver(household: UUID) -> CheckupPerson {
        CheckupPerson(id: StableID.make(from: "checkup-person|oliver|\(household.uuidString)"), name: "Oliver",
                      emoji: "👶", colorHex: "#7FB7BE")
    }

    /// The check-ups from the table. `person` gives the id for "bara", "matej", "viki", "oliver".
    public static func checkups(household: UUID, person: (String) -> UUID?) -> [Checkup] {
        rows.compactMap { row in
            guard let personID = person(row.person) else { return nil }
            return Checkup(id: StableID.make(from: "checkup-table|\(household.uuidString)|\(row.person)|\(row.name)"),
                           personID: personID, title: row.name, lastDate: LocalDate(row.year, row.month, 1),
                           intervalMonths: row.months, createdAt: Date(timeIntervalSince1970: 1_798_000_000))
        }
    }
}
