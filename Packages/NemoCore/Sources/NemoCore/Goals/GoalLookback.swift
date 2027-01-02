import Foundation

/// A month or a year to look back at.
public struct LookbackSpan: Hashable, Identifiable, Sendable {
    /// `.month` or `.year`.
    public var horizon: Goal.Horizon
    public var start: LocalDate

    public init(_ horizon: Goal.Horizon, containing day: LocalDate) {
        self.horizon = horizon
        start = horizon.period(containing: day).lowerBound
    }

    public var range: ClosedRange<LocalDate> { horizon.period(containing: start) }
    public var previous: LookbackSpan { LookbackSpan(horizon, containing: start.adding(days: -1)) }
    public var next: LookbackSpan { LookbackSpan(horizon, containing: range.upperBound.adding(days: 1)) }
    public var id: String { key }
    public var key: String { "\(horizon.rawValue)-\(start)" }

    /// "Leden 2027", "Rok 2027".
    public var title: String {
        let label = horizon.label(for: start)
        return horizon == .year ? "Rok \(label)" : label.prefix(1).uppercased() + label.dropFirst()
    }

    /// "Ohlédnutí za lednem", "Ohlédnutí za rokem 2027".
    public var heading: String {
        horizon == .year ? "Ohlédnutí za rokem \(start.year)" : "Ohlédnutí za \(Self.instrumental[start.month - 1])"
    }

    /// "za leden", "za rok".
    var during: String { horizon == .year ? "za rok" : "za \(Goal.monthNames[start.month - 1])" }

    private static let instrumental = ["lednem", "únorem", "březnem", "dubnem", "květnem", "červnem", "červencem",
                                       "srpnem", "zářím", "říjnem", "listopadem", "prosincem"]
}

/// "Co si vzít dál": written at a look back, shown over the goals in the following month or year.
public struct GoalReflection: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var horizon: Goal.Horizon
    public var start: LocalDate
    public var text: String

    public init(span: LookbackSpan, text: String) {
        // The same on every device, so two of them never make two for one month.
        id = StableID.make(from: "goal-reflection|\(span.key)")
        horizon = span.horizon
        start = span.start
        self.text = text
    }

    public var span: LookbackSpan { LookbackSpan(horizon, containing: start) }
}

/// What the check-ins of a month or a year say: what worked, what got in the way most often.
public struct GoalLookback: Sendable {
    public struct Item: Identifiable, Hashable, Sendable {
        public var goal: Goal
        public var lines: [String]
        public var id: UUID { goal.id }
    }

    public struct TagCount: Identifiable, Hashable, Sendable {
        public var tag: String
        public var count: Int
        public var id: String { tag }

        public init(tag: String, count: Int) {
            self.tag = tag
            self.count = count
        }
    }

    public var span: LookbackSpan
    /// Goals that moved on or were achieved.
    public var wins: [Item] = []
    /// Goals that were looked at but didn't move, or didn't work out.
    public var others: [Item] = []
    /// "Co drhne" answers, most frequent first.
    public var obstacles: [TagCount] = []
    /// "Co se daří" answers, most frequent first.
    public var helpers: [TagCount] = []
    /// Own answers (they may be either).
    public var custom: [TagCount] = []

    public var isEmpty: Bool { wins.isEmpty && others.isEmpty && obstacles.isEmpty && helpers.isEmpty && custom.isEmpty }

    /// What Nemo suggests to take on, by what got in the way most often.
    public var tip: String? { obstacles.first.flatMap { Self.tips[$0.tag] } }

    /// `memberIDs`: whose answers count (a shared goal has the other person's too).
    public static func build(_ goals: [Goal], span: LookbackSpan, today: LocalDate, memberIDs: Set<UUID>) -> GoalLookback {
        var result = GoalLookback(span: span)
        var tags: [String: Int] = [:]
        let range = span.range
        for goal in goals where goal.startsOn <= range.upperBound {
            let entries = goal.checkIns(in: range)
            for entry in entries where entry.memberID.map(memberIDs.contains) ?? true {
                for tag in entry.tags ?? [] { tags[tag, default: 0] += 1 }
            }

            var lines: [String] = []
            var moved = false
            let outcome = range.contains(goal.finishedOn ?? goal.endsOn) ? goal.outcome : nil
            if let outcome {
                lines.append("\(outcome.emoji) \(outcome.czech)")
                moved = outcome != .missed
            }
            let steps = goal.milestones.filter { $0.doneOn.map(range.contains) ?? false }
            if !steps.isEmpty {
                lines.append("Hotové kroky: " + Czech.list(steps.map(\.title)))
                moved = moved || outcome == nil
            }
            switch goal.measure {
            case .target:
                let end = goal.value(on: range.upperBound)
                let change = end - goal.value(on: range.lowerBound.adding(days: -1))
                if change != 0 || !entries.isEmpty {
                    let unit = goal.unit.isEmpty ? "" : " \(goal.unit)"
                    let sign = change > 0 ? "+" : (change < 0 ? "−" : "")
                    lines.append("\(Goal.format(end)) z \(Goal.format(goal.target ?? 0))\(unit) (\(sign)\(Goal.format(abs(change))) \(span.during))")
                }
                let up = (goal.target ?? 0) >= goal.startValue
                if outcome == nil, up ? change > 0 : change < 0 { moved = true }
            case .feeling where !entries.isEmpty:
                let mood = Double(entries.map(\.mood).reduce(0, +)) / Double(entries.count)
                lines.append("Průměrně \(Goal.moods[Int(mood.rounded()) - 1])")
                if outcome == nil, mood >= 3.5 { moved = true }
            case .milestones where steps.isEmpty && !entries.isEmpty:
                lines.append("Žádný nový krok")
            default: break
            }
            guard !lines.isEmpty else { continue }
            let item = Item(goal: goal, lines: lines)
            if moved { result.wins.append(item) } else { result.others.append(item) }
        }
        let order: (Item, Item) -> Bool = { a, b in
            (a.goal.outcome == .achieved ? 0 : 1, a.goal.title) < (b.goal.outcome == .achieved ? 0 : 1, b.goal.title)
        }
        result.wins.sort(by: order)
        result.others.sort(by: order)

        let counted = tags.map { TagCount(tag: $0.key, count: $0.value) }
            .sorted { ($1.count, $0.tag) < ($0.count, $1.tag) }
        let good = Set(Goal.feelingGroups[0].options), bad = Set(Goal.feelingGroups[1].options), known = Set(Goal.feelings)
        result.helpers = counted.filter { good.contains($0.tag) }
        result.obstacles = counted.filter { bad.contains($0.tag) }
        result.custom = counted.filter { !known.contains($0.tag) }
        return result
    }

    /// The look back waiting on Today: last year's through January, last month's for the first ten
    /// days. Only when there is something to see and nothing was written or closed yet.
    public static func waiting(_ goals: [Goal], reflections: [GoalReflection], closed: Set<String>, today: LocalDate,
                               memberIDs: Set<UUID>) -> GoalLookback? {
        var spans: [LookbackSpan] = []
        if today.month == 1 { spans.append(LookbackSpan(.year, containing: today).previous) }
        if today.day <= 10 { spans.append(LookbackSpan(.month, containing: today).previous) }
        for span in spans where !closed.contains(span.key) && !reflections.contains(where: { $0.span == span }) {
            let lookback = build(goals, span: span, today: today, memberIDs: memberIDs)
            if !lookback.isEmpty { return lookback }
        }
        return nil
    }

    /// What was taken on from last month and last year, to keep in sight now.
    public static func carried(_ reflections: [GoalReflection], today: LocalDate) -> [GoalReflection] {
        [Goal.Horizon.year, .month].compactMap { horizon in
            let span = LookbackSpan(horizon, containing: today).previous
            return reflections.first { $0.span == span && !$0.text.isEmpty }
        }
    }

    static let tips: [String: String] = [
        "🐢 Jde to pomalu": "I pomalý pokrok se počítá. Zkus menší kousek, ale pravidelně.",
        "⏰ Nemám čas": "Nejčastěji chyběl čas. Zkus si na cíl vybrat jeden pevný den v týdnu.",
        "😴 Chybí motivace": "Připomeň si, proč je cíl důležitý, a začni tím nejsnazším.",
        "🧱 Zasekla jsem se": "Rozděl další krok na menší a dej mu termín.",
        "😩 Jsem unavená": "Uber na tempu. Méně a v klidu je lepší než vůbec.",
        "🤒 Nebylo mi dobře": "Zdraví má přednost. Začni zase zlehka.",
        "💸 Chybí peníze": "Zkus menší částku, nebo krok, který nic nestojí.",
        "🌀 Moc věcí najednou": "Vyber si na další období jeden hlavní cíl, ostatní počkají.",
        "📱 Rozptyluju se": "Zkus na cíl půl hodiny s telefonem v jiné místnosti.",
        "😟 Mám obavy": "Popovídej si o tom s někým blízkým a udělej jen ten první krok.",
        "🎄 Svátky / návštěvy": "Svátky jsou výjimka. Stačí se zase chytit.",
        "✈️ Byla jsem pryč": "Cesty plán rozhodí. Naplánuj si předem, co půjde i na cestách.",
    ]
}

extension Goal {
    /// The check-ins that talk about `range`. A check-in looks back at the time since the one before,
    /// so the one on 2 February still belongs to January.
    func checkIns(in range: ClosedRange<LocalDate>) -> [CheckIn] {
        var previous = startsOn
        return checkIns.sorted { $0.date < $1.date }.filter { entry in
            let days = max(0, previous.days(until: entry.date))
            defer { previous = entry.date }
            return range.contains(entry.date.adding(days: -((days + 1) / 2)))
        }
    }
}
