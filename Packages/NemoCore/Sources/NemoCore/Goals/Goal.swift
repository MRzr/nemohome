import Foundation

/// A resolution or long-term goal ("Přečíst 12 knih", "Ušetřit na dovolenou").
///
/// Unlike a habit it is never ticked off daily: once a week or once a month there is a short
/// check-in (how it's going, where you are now), and NEMO compares the progress with the time
/// that has passed to tell whether the goal is on track.
public struct Goal: Identifiable, Codable, Hashable, Sendable {
    /// How long the goal runs.
    public enum Horizon: String, Codable, CaseIterable, Sendable {
        case year, quarter, month

        public var czech: String {
            switch self {
            case .year: "Roční"
            case .quarter: "Čtvrtletní"
            case .month: "Měsíční"
            }
        }

        /// The period of this length that contains `day`: the calendar year, quarter or month.
        public func period(containing day: LocalDate) -> ClosedRange<LocalDate> {
            switch self {
            case .year:
                return LocalDate(day.year, 1, 1)...LocalDate(day.year, 12, 31)
            case .quarter:
                let first = (day.month - 1) / 3 * 3 + 1
                let start = LocalDate(day.year, first, 1)
                return start...start.adding(months: 2).endOfMonth
            case .month:
                return day.startOfMonth...day.endOfMonth
            }
        }

        /// The period right after the one containing `day`.
        public func nextPeriod(after day: LocalDate) -> ClosedRange<LocalDate> {
            period(containing: period(containing: day).upperBound.adding(days: 1))
        }

        /// "2027", "1. čtvrtletí 2027", "leden 2027".
        public func label(for start: LocalDate) -> String {
            switch self {
            case .year: return "\(start.year)"
            case .quarter: return "\((start.month - 1) / 3 + 1). čtvrtletí \(start.year)"
            case .month: return "\(Goal.monthNames[start.month - 1]) \(start.year)"
            }
        }
    }

    /// How often NEMO asks how it's going.
    public enum Cadence: String, Codable, CaseIterable, Sendable {
        case weekly, monthly

        public var czech: String { self == .weekly ? "Jednou týdně" : "Jednou měsíčně" }
    }

    /// What progress is measured in.
    public enum Measure: String, Codable, CaseIterable, Sendable {
        /// A number to reach: 12 books, 500 km, 50 000 Kč.
        case target
        /// A list of steps: plan, book, pack…
        case milestones
        /// Just how it feels (1–5), for goals like "Víc odpočívat".
        case feeling

        public var czech: String {
            switch self {
            case .target: "Číslo"
            case .milestones: "Kroky"
            case .feeling: "Pocit"
            }
        }

        public var detail: String {
            switch self {
            case .target: "Např. 12 knih, 500 km, 50 000 Kč"
            case .milestones: "Cíl rozdělený na menší kroky"
            case .feeling: "Jen jak se daří, na stupnici 1–5"
            }
        }
    }

    /// Where the goal stands compared with the time that has passed.
    public enum Pace: String, Sendable {
        case notStarted, ahead, onTrack, behind, achieved, missed

        public var czech: String {
            switch self {
            case .notStarted: "Začíná"
            case .ahead: "Napřed"
            case .onTrack: "Na dobré cestě"
            case .behind: "Trochu pozadu"
            case .achieved: "Splněno"
            case .missed: "Nevyšlo"
            }
        }

        public var emoji: String {
            switch self {
            case .notStarted: "🌱"
            case .ahead: "🚀"
            case .onTrack: "🐠"
            case .behind: "🐢"
            case .achieved: "🏆"
            case .missed: "🌧️"
            }
        }
    }

    /// How a finished goal turned out (set at the final review).
    public enum Outcome: String, Codable, CaseIterable, Sendable {
        case achieved, partly, missed

        public var czech: String {
            switch self {
            case .achieved: "Splněno"
            case .partly: "Napůl"
            case .missed: "Nevyšlo"
            }
        }

        public var emoji: String {
            switch self {
            case .achieved: "🏆"
            case .partly: "🌗"
            case .missed: "🌧️"
            }
        }
    }

    public struct Milestone: Identifiable, Codable, Hashable, Sendable {
        public var id: UUID
        public var title: String
        public var doneOn: LocalDate?
        /// Optional date to have it done by; the nearest one shows on Today.
        /// Stored apart from the goal, see `GoalExtras`.
        public var dueOn: LocalDate?

        public init(id: UUID = UUID(), title: String, doneOn: LocalDate? = nil, dueOn: LocalDate? = nil) {
            self.id = id
            self.title = title
            self.doneOn = doneOn
            self.dueOn = dueOn
        }

        public var isDone: Bool { doneOn != nil }
    }

    /// One look at the goal: how it feels, where it is now, a short note.
    public struct CheckIn: Identifiable, Codable, Hashable, Sendable {
        public var id: UUID
        public var date: LocalDate
        /// 1 (😣) … 5 (🤩).
        public var mood: Int
        /// For number goals: the total reached so far (not the increase).
        public var value: Double?
        public var note: String
        public var memberID: UUID?
        /// Quick answers tapped at the check-in ("Nemám čas", "Daří se"); see `Goal.feelings`.
        public var tags: [String]?

        public init(id: UUID = UUID(), date: LocalDate, mood: Int, value: Double? = nil, note: String = "",
                    memberID: UUID? = nil, tags: [String] = []) {
            self.id = id
            self.date = date
            self.mood = min(5, max(1, mood))
            self.value = value
            self.note = note
            self.memberID = memberID
            self.tags = tags.isEmpty ? nil : tags
        }
    }

    /// Tap-to-answer options for "Jak se daří?" (most useful for feeling goals).
    public static let feelingGroups: [(title: String, options: [String])] = [
        ("Co se daří", ["💪 Daří se", "✨ Líp, než jsem čekala", "🎉 Mám radost", "🏃 Mám energii",
                        "🧘 Jsem v klidu", "📈 Vidím pokrok", "🔥 Chytlo mě to", "🤝 Pomohl mi někdo",
                        "🎯 Splnila jsem plán", "🌱 Je to už zvyk"]),
        ("Co drhne", ["🐢 Jde to pomalu", "⏰ Nemám čas", "😴 Chybí motivace", "🧱 Zasekla jsem se",
                      "😩 Jsem unavená", "🤒 Nebylo mi dobře", "💸 Chybí peníze", "🌀 Moc věcí najednou",
                      "📱 Rozptyluju se", "😟 Mám obavy", "🎄 Svátky / návštěvy", "✈️ Byla jsem pryč"]),
        ("Co dál", ["🔁 Začínám znovu", "🙋 Potřebuju pomoc", "✂️ Zmenším cíl", "📅 Naplánuju si čas",
                    "🎁 Odměním se", "👯 Zapojím ostatní", "📝 Rozdělím na kroky", "⏸️ Dám si pauzu"]),
    ]
    public static let feelings: [String] = feelingGroups.flatMap(\.options)

    /// How often each quick answer was picked, most frequent first (for the overview).
    public var feelingCounts: [(tag: String, count: Int)] {
        var counts: [String: Int] = [:]
        for tag in checkIns.flatMap({ $0.tags ?? [] }) { counts[tag, default: 0] += 1 }
        return counts.map { ($0.key, $0.value) }.sorted { ($0.count, $1.tag) > ($1.count, $0.tag) }
    }

    public static let moods = ["😣", "😕", "😐", "🙂", "🤩"]
    public static let monthNames = ["leden", "únor", "březen", "duben", "květen", "červen", "červenec",
                                    "srpen", "září", "říjen", "listopad", "prosinec"]

    public var id: UUID
    public var title: String
    /// SF Symbol.
    public var symbol: String
    public var colorHex: String
    /// Why it matters ("Abych měla víc energie"); shown in the detail and at check-ins.
    public var why: String
    public var horizon: Horizon
    public var startsOn: LocalDate
    public var endsOn: LocalDate
    public var cadence: Cadence
    public var measure: Measure
    /// For `.target`: the number to reach and its unit ("knih", "km", "Kč").
    public var target: Double?
    public var unit: String
    /// Where the number starts (e.g. savings already 10 000 Kč).
    public var startValue: Double
    public var milestones: [Milestone]
    public var checkIns: [CheckIn]
    public var ownerID: UUID?
    /// Shared goals are seen (and checked in) by the whole household; others only by the owner.
    public var shared: Bool
    public var createdAt: Date
    /// Set at the final review; a goal with an outcome is finished.
    public var outcome: Outcome?
    /// The day of the final review when it came before `endsOn` (else the goal counts as finished
    /// on `endsOn`). Stored apart from the goal, see `GoalExtras`.
    public var finishedOn: LocalDate?

    public init(id: UUID = UUID(), title: String, symbol: String = "target", colorHex: String = "#F28C38",
                why: String = "", horizon: Horizon = .year, startsOn: LocalDate, endsOn: LocalDate,
                cadence: Cadence = .weekly, measure: Measure = .target, target: Double? = nil, unit: String = "",
                startValue: Double = 0, milestones: [Milestone] = [], checkIns: [CheckIn] = [],
                ownerID: UUID? = nil, shared: Bool = false, createdAt: Date = Date(), outcome: Outcome? = nil) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.colorHex = colorHex
        self.why = why
        self.horizon = horizon
        self.startsOn = startsOn
        self.endsOn = max(startsOn, endsOn)
        self.cadence = cadence
        self.measure = measure
        self.target = target
        self.unit = unit
        self.startValue = startValue
        self.milestones = milestones
        self.checkIns = checkIns
        self.ownerID = ownerID
        self.shared = shared
        self.createdAt = createdAt
        self.outcome = outcome
    }

    /// A new goal for the current period of `horizon` (this year, quarter or month), starting today.
    public static func new(title: String = "", horizon: Horizon, today: LocalDate, cadence: Cadence? = nil) -> Goal {
        let period = horizon.period(containing: today)
        return Goal(title: title, horizon: horizon, startsOn: today, endsOn: period.upperBound,
                    cadence: cadence ?? (horizon == .month ? .weekly : (horizon == .year ? .monthly : .weekly)))
    }

    // MARK: - Progress

    public var isFinished: Bool { outcome != nil }
    public var lastCheckIn: CheckIn? { checkIns.max { ($0.date, $0.id.uuidString) < ($1.date, $1.id.uuidString) } }
    /// The number reached so far (start value until the first check-in).
    public var currentValue: Double { checkIns.sorted { $0.date < $1.date }.last { $0.value != nil }?.value ?? startValue }

    /// 0…1: how far along the goal is.
    public var progress: Double {
        switch measure {
        case .target:
            guard let target, target != startValue else { return 0 }
            return min(1, max(0, (currentValue - startValue) / (target - startValue)))
        case .milestones:
            guard !milestones.isEmpty else { return 0 }
            return Double(milestones.filter(\.isDone).count) / Double(milestones.count)
        case .feeling:
            // The average of the last three check-ins, 1 → 0 and 5 → 1.
            let recent = checkIns.sorted { $0.date < $1.date }.suffix(3)
            guard !recent.isEmpty else { return 0 }
            return (Double(recent.map(\.mood).reduce(0, +)) / Double(recent.count) - 1) / 4
        }
    }

    /// 0…1: the share of the goal's time that has passed by the end of `day`.
    public func elapsed(on day: LocalDate) -> Double {
        let total = startsOn.days(until: endsOn) + 1
        let done = startsOn.days(until: day) + 1
        return min(1, max(0, Double(done) / Double(total)))
    }

    /// 0…1: where the goal should be by `day`. Time passed, except for steps with dates: those
    /// are expected only once their own date is over.
    public func expected(on day: LocalDate) -> Double {
        guard measure == .milestones, milestones.contains(where: { $0.dueOn != nil }) else { return elapsed(on: day) }
        let even = elapsed(on: day)
        let sum = milestones.map { step in step.dueOn.map { $0 < day ? 1 : 0 } ?? even }.reduce(0, +)
        return sum / Double(milestones.count)
    }

    public func pace(on day: LocalDate) -> Pace {
        if let outcome { return outcome == .missed ? .missed : .achieved }
        if measure != .feeling && progress >= 1 { return .achieved }
        if checkIns.isEmpty && !milestones.contains(where: \.isDone) { return .notStarted }
        if measure == .feeling {
            guard let mood = lastCheckIn?.mood else { return .notStarted }
            return mood >= 5 ? .ahead : (mood >= 3 ? .onTrack : .behind)
        }
        let difference = progress - expected(on: day)
        if difference >= 0.1 { return .ahead }
        if difference <= -0.15 { return .behind }
        return .onTrack
    }

    /// For number goals: how much is still needed per week to make it in time ("1,5 knihy týdně").
    public func neededPerWeek(on day: LocalDate) -> Double? {
        guard measure == .target, let target, !isFinished, day <= endsOn else { return nil }
        let left = target - currentValue
        guard left > 0 else { return nil }
        let weeks = max(1, Double(day.days(until: endsOn) + 1) / 7)
        return left / weeks
    }

    // MARK: - Check-ins

    /// When the next check-in is due: a week (or month) after the last one, or after the start.
    /// The last one is always on the final day, for the review.
    public var nextCheckIn: LocalDate {
        let from = lastCheckIn?.date ?? startsOn
        let next = cadence == .weekly ? from.adding(days: 7) : from.adding(months: 1)
        return min(next, endsOn)
    }

    /// True when it's time for a check-in (not before the goal starts, not once it's finished).
    public func isCheckInDue(on day: LocalDate) -> Bool {
        guard !isFinished, day >= startsOn else { return false }
        if let last = lastCheckIn?.date, last >= day { return false }
        return day >= nextCheckIn
    }

    /// The goal's time is up and it waits for the final review (Splněno / Napůl / Nevyšlo).
    public func needsReview(on day: LocalDate) -> Bool { !isFinished && day > endsOn }

    /// The outcome NEMO suggests at the review.
    public var suggestedOutcome: Outcome {
        switch measure {
        case .feeling:
            let mood = lastCheckIn?.mood ?? 3
            return mood >= 4 ? .achieved : (mood >= 3 ? .partly : .missed)
        default:
            return progress >= 1 ? .achieved : (progress >= 0.5 ? .partly : .missed)
        }
    }

    /// Check-ins made in time, counted back from the newest (a gap longer than the cadence
    /// plus a few days' grace ends the run).
    public var checkInStreak: Int {
        let dates = checkIns.map(\.date).sorted(by: >)
        guard var previous = dates.first else { return 0 }
        var count = 1
        let grace = cadence == .weekly ? 10 : 35
        for date in dates.dropFirst() {
            if date.days(until: previous) > grace { break }
            if date != previous { count += 1 }
            previous = date
        }
        return count
    }

    /// Adds a check-in (one per day: a second one the same day replaces the first).
    public mutating func checkIn(_ entry: CheckIn) {
        checkIns.removeAll { $0.date == entry.date }
        checkIns.append(entry)
        checkIns.sort { $0.date < $1.date }
    }

    /// The same goal for the next period ("Pokračovat i příští měsíc"): fresh check-ins and steps,
    /// a number goal starts again from zero (savings continue from where they are).
    public func continued(today: LocalDate, keepValue: Bool = false) -> Goal {
        let period = horizon.nextPeriod(after: endsOn)
        let start = max(period.lowerBound, today)
        return Goal(title: title, symbol: symbol, colorHex: colorHex, why: why, horizon: horizon,
                    startsOn: start, endsOn: max(start, period.upperBound),
                    cadence: cadence, measure: measure, target: target, unit: unit,
                    startValue: keepValue ? currentValue : 0,
                    milestones: milestones.map { Milestone(title: $0.title) }, ownerID: ownerID, shared: shared)
    }

    /// "Rok 2027", "Leden 2027"; for goals that don't match a calendar period, the dates.
    public var periodLabel: String {
        let period = horizon.period(containing: startsOn)
        if period.upperBound == endsOn {
            let label = horizon.label(for: period.lowerBound)
            return horizon == .year ? "Rok \(label)" : label.prefix(1).uppercased() + label.dropFirst()
        }
        return "\(startsOn.day). \(startsOn.month). – \(endsOn.day). \(endsOn.month). \(endsOn.year)"
    }

    /// "8 z 12 knih", "3 z 5 kroků", "🙂 naposledy".
    public var progressText: String {
        switch measure {
        case .target:
            let unitText = unit.isEmpty ? "" : " \(unit)"
            return "\(Goal.format(currentValue)) z \(Goal.format(target ?? 0))\(unitText)"
        case .milestones:
            return "\(milestones.filter(\.isDone).count) z \(Czech.count(milestones.count, "kroku", "kroků", "kroků"))"
        case .feeling:
            return lastCheckIn.map { "\(Goal.moods[$0.mood - 1]) naposledy" } ?? "Zatím bez check-inu"
        }
    }

    /// 12 → "12", 1.5 → "1,5", 50000 → "50 000".
    public static func format(_ value: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.numberStyle = .decimal
        f.maximumFractionDigits = value.magnitude < 10 ? 1 : 0
        f.groupingSeparator = " "
        f.usesGroupingSeparator = value.magnitude >= 10_000
        return f.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

/// The whole picture for the goals tab and notifications.
public enum Goals {
    /// Active goals first (waiting for a check-in, then by end date), finished ones are left out.
    public static func active(_ goals: [Goal], today: LocalDate) -> [Goal] {
        goals.filter { !$0.isFinished }
            .sorted {
                ($0.isCheckInDue(on: today) || $0.needsReview(on: today) ? 0 : 1, $0.endsOn, $0.title)
                    < ($1.isCheckInDue(on: today) || $1.needsReview(on: today) ? 0 : 1, $1.endsOn, $1.title)
            }
    }

    public static func due(_ goals: [Goal], today: LocalDate) -> [Goal] {
        active(goals, today: today).filter { $0.isCheckInDue(on: today) || $0.needsReview(on: today) }
    }

    /// Finished goals, newest first.
    public static func finished(_ goals: [Goal]) -> [Goal] {
        goals.filter(\.isFinished).sorted { ($0.endsOn, $0.title) > ($1.endsOn, $1.title) }
    }

    /// The year's summary: how many goals are on track or done, and the average progress.
    public struct YearSummary: Equatable, Sendable {
        public var total: Int
        public var onTrack: Int
        public var achieved: Int
        public var averageProgress: Double
    }

    public static func summary(_ goals: [Goal], year: Int, today: LocalDate) -> YearSummary {
        let inYear = goals.filter { $0.startsOn.year == year || $0.endsOn.year == year }
        let paces = inYear.map { $0.pace(on: today) }
        let average = inYear.isEmpty ? 0 : inYear.map { $0.isFinished && $0.outcome == .achieved ? 1 : $0.progress }
            .reduce(0, +) / Double(inYear.count)
        return YearSummary(total: inYear.count,
                           onTrack: paces.filter { [.ahead, .onTrack, .notStarted].contains($0) }.count,
                           achieved: paces.filter { $0 == .achieved }.count,
                           averageProgress: average)
    }

    /// Ideas to start from when adding a goal.
    public static let templates: [Goal] = {
        let d = LocalDate(2000, 1, 1)
        return [
            Goal(title: "Přečíst 12 knih", symbol: "book.fill", colorHex: "#9B7BE0", horizon: .year, startsOn: d, endsOn: d,
                 cadence: .monthly, measure: .target, target: 12, unit: "knih"),
            Goal(title: "Uběhnout 500 km", symbol: "figure.run", colorHex: "#22B5A5", horizon: .year, startsOn: d, endsOn: d,
                 cadence: .weekly, measure: .target, target: 500, unit: "km"),
            Goal(title: "Ušetřit na dovolenou", symbol: "banknote.fill", colorHex: "#2EA86B", horizon: .year, startsOn: d, endsOn: d,
                 cadence: .monthly, measure: .target, target: 50_000, unit: "Kč"),
            Goal(title: "Vyklidit sklep", symbol: "shippingbox.fill", colorHex: "#E8A23A", horizon: .quarter, startsOn: d, endsOn: d,
                 cadence: .weekly, measure: .milestones,
                 milestones: ["Roztřídit věci", "Odvézt do sběrného dvora", "Prodat, co se dá", "Uklidit police"].map { Goal.Milestone(title: $0) }),
            Goal(title: "Naučit se nový jazyk", symbol: "character.bubble.fill", colorHex: "#4C9BF5", horizon: .year, startsOn: d, endsOn: d,
                 cadence: .monthly, measure: .milestones,
                 milestones: ["Vybrat kurz", "Zvládnout základy", "První rozhovor", "Přečíst knížku"].map { Goal.Milestone(title: $0) }),
            Goal(title: "Víc odpočívat", symbol: "moon.stars.fill", colorHex: "#5AA6E0", horizon: .month, startsOn: d, endsOn: d,
                 cadence: .weekly, measure: .feeling),
            Goal(title: "Méně času na telefonu", symbol: "iphone.slash", colorHex: "#E5484D", horizon: .month, startsOn: d, endsOn: d,
                 cadence: .weekly, measure: .feeling),
            Goal(title: "3 výlety s rodinou", symbol: "map.fill", colorHex: "#F28C38", horizon: .year, startsOn: d, endsOn: d,
                 cadence: .monthly, measure: .target, target: 3, unit: "výlety"),
        ]
    }()

    /// Word roots (no accents) → an Apple icon, checked in order. "Uběhnout půlmaraton" → figure.run.
    static let symbolHints: [(roots: [String], symbol: String)] = [
        (["behat", "behu", "beh ", "uběh", "ubehn", "maraton", "pulmaraton", "km"], "figure.run"),
        (["kolo", "kole", "cyklo"], "bicycle"),
        (["plav", "bazen"], "figure.pool.swim"),
        (["joga", "jogu", "medit", "klid", "stres", "mindful"], "figure.mind.and.body"),
        (["posilov", "cvic", "fitk", "fitness", "sval", "kliky", "drep", "trenink"], "dumbbell.fill"),
        (["hory", "hor ", "turist", "vrchol", "vylez", "vyslap"], "mountain.2.fill"),
        (["zhubn", "kil", "vaha", "vahu", "dieta", "jist", "jidl", "zdrav", "cukr", "sladk"], "fork.knife"),
        (["vod", "pit", "napit"], "drop.fill"),
        (["spat", "spanek", "spank", "vyspat", "postel", "vstav"], "bed.double.fill"),
        (["alkohol", "piti", "pivo", "vino"], "wineglass"),
        (["kour", "cigaret"], "nosign"),
        (["telefon", "mobil", "socialni", "instagram", "obrazovk", "detox"], "iphone.slash"),
        (["cist", "knih", "precist"], "book.fill"),
        (["jazyk", "anglic", "nemc", "spanel", "franc", "italsk", "slovick"], "character.bubble.fill"),
        (["skol", "studi", "zkousk", "kurz", "certifik", "naucit", "uceni"], "graduationcap.fill"),
        (["hudb", "kytar", "klavir", "zpiv", "nastroj"], "music.note"),
        (["kresl", "malov", "obraz", "tvor"], "paintbrush.fill"),
        (["fot"], "camera.fill"),
        (["usetr", "spor", "penez", "korun", "kc", "dluh", "investic", "rozpoc", "financ"], "banknote.fill"),
        (["prac", "kariér", "karier", "povys", "firm", "podnik", "klient"], "briefcase.fill"),
        (["cest", "dovolen", "vylet", "navstiv", "zem", "mest"], "airplane"),
        (["dum", "domu", "byt", "uklid", "rekonstr", "zahrad", "vyklid", "declutter"], "house.fill"),
        (["rodin", "dite", "deti", "partner", "manzel", "rodic", "babick", "kamarad", "pratel"], "heart.fill"),
        (["pes", "psa", "koc", "zvire"], "pawprint.fill"),
        (["darek", "dark", "pomoc", "charit", "dobrovol"], "gift.fill"),
        (["kvetin", "rostlin", "priroda", "les"], "leaf.fill"),
        (["varit", "vareni", "recept", "pect"], "frying.pan.fill"),
    ]

    /// An icon that fits the goal's words; nil when nothing fits (keep what is there).
    public static func suggestedSymbol(for title: String) -> String? {
        let key = " " + title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ"))
            .lowercased() + " "
        for hint in symbolHints {
            for root in hint.roots {
                let folded = root.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
                if key.contains(" " + folded) { return hint.symbol }
            }
        }
        return nil
    }

    /// Pastel colours to pick from.
    public static let colors = ["#F28C38", "#FF8FA3", "#9B7BE0", "#4C9BF5", "#5AA6E0", "#22B5A5", "#2EA86B", "#E8A23A", "#E5484D"]
    public static let symbols = ["target", "flag.fill", "star.fill", "book.fill", "figure.run", "dumbbell.fill",
                                 "banknote.fill", "heart.fill", "leaf.fill", "moon.stars.fill", "airplane",
                                 "map.fill", "paintbrush.fill", "music.note", "character.bubble.fill",
                                 "graduationcap.fill", "house.fill", "shippingbox.fill", "iphone.slash",
                                 "fork.knife", "drop.fill", "figure.mind.and.body", "camera.fill", "gift.fill"]
}
