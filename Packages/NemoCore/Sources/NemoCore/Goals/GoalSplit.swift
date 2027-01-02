import Foundation

/// A year's number goal split into quarters (a quarter's into months): "12 knih" = 3 per quarter.
/// Nothing is stored: it's worked out from the goal and its check-ins, so what didn't get done
/// spreads over the rest by itself.
public struct GoalSplit: Equatable, Sendable {
    public enum State: Sendable { case past, current, future }

    public struct Part: Equatable, Sendable, Identifiable {
        /// "1. čtvrtletí", "leden".
        public var label: String
        public var range: ClosedRange<LocalDate>
        /// How much to do in this part, counted from where the goal stood when the part began.
        public var planned: Double
        /// How much it was at the very start.
        public var original: Double
        /// How much was done in it (0 for the future).
        public var done: Double
        public var state: State

        public var id: LocalDate { range.lowerBound }
        public var isMet: Bool { done >= planned - 0.0001 }

        /// "1 z 3 knih", for the future "3 knih"; "volno" when nothing is left for it.
        public func text(unit: String) -> String {
            let unit = unit.isEmpty ? "" : " \(unit)"
            if planned == 0 { return done > 0 ? "+\(Goal.format(done))\(unit)" : "volno" }
            if state == .future { return "\(Goal.format(planned))\(unit)" }
            return "\(Goal.format(done)) z \(Goal.format(planned))\(unit)"
        }
    }

    public var parts: [Part]
    /// How far behind (+) or ahead (−) of the first plan the goal was when the current part began.
    public var behind: Double

    public var current: Part? { parts.first { $0.state == .current } }
}

extension Goal {
    /// The number reached by the end of `day`. Between two check-ins it grows evenly, so a check-in
    /// on 2 April still counts for the first quarter.
    public func value(on day: LocalDate) -> Double {
        var before = (date: startsOn.adding(days: -1), value: startValue)
        for entry in checkIns.sorted(by: { $0.date < $1.date }) {
            guard let value = entry.value else { continue }
            if entry.date <= day { before = (entry.date, value); continue }
            guard day > before.date else { return before.value }
            let share = Double(before.date.days(until: day)) / Double(before.date.days(until: entry.date))
            let step = Goal.isWhole(before.value) && Goal.isWhole(value) ? 1 : 0.1
            return ((before.value + (value - before.value) * share) / step).rounded() * step
        }
        return before.value
    }

    /// The goal in quarters or months; nil when there is nothing to split.
    public func split(on today: LocalDate) -> GoalSplit? {
        guard measure == .target, let target, horizon != .month else { return nil }
        let total = abs(target - startValue)
        guard total > 1 else { return nil }
        let direction: Double = target >= startValue ? 1 : -1
        let unit: Horizon = horizon == .year ? .quarter : .month

        var ranges: [ClosedRange<LocalDate>] = [], weights: [Double] = [], labels: [String] = []
        var day = startsOn
        while day <= endsOn {
            let period = unit.period(containing: day)
            let end = min(period.upperBound, endsOn)
            let share = Double(day.days(until: end) + 1) / Double(period.lowerBound.days(until: period.upperBound) + 1)
            ranges.append(day...end)
            // A few days missing at the start (a resolution made on 2 January) don't matter.
            weights.append(share >= 0.8 ? 1 : share)
            labels.append(unit == .quarter ? "\((day.month - 1) / 3 + 1). čtvrtletí" : Goal.monthNames[day.month - 1])
            day = end.adding(days: 1)
        }
        guard ranges.count > 1 else { return nil }

        let step: Double = total >= 10_000 ? 100 : (total >= 1_000 ? 10 : (Goal.isWhole(total) ? 1 : 0.1))
        func amounts(_ amount: Double, from index: Int) -> [Double] {
            let rest = weights[index...]
            let sum = rest.reduce(0, +)
            var passed = 0.0, given = 0.0
            return rest.enumerated().map { offset, weight in
                passed += weight
                let upTo = offset == rest.count - 1 ? amount
                    : min(amount, (amount * passed / sum / step).rounded() * step)
                defer { given = upTo }
                return max(0, upTo - given)
            }
        }
        func reached(before index: Int) -> Double {
            direction * (value(on: ranges[index].lowerBound.adding(days: -1)) - startValue)
        }

        let original = amounts(total, from: 0)
        /// The part running today; before the goal starts the first one, after its end none.
        let now = today < startsOn ? 0 : (ranges.firstIndex { $0.contains(today) } ?? ranges.count)
        let ahead = now < ranges.count ? amounts(max(0, total - reached(before: now)), from: now) : []
        let parts = ranges.indices.map { i -> GoalSplit.Part in
            let state: GoalSplit.State = i < now ? .past : (i == now && today >= startsOn ? .current : .future)
            let planned = i < now ? amounts(max(0, total - reached(before: i)), from: i)[0] : ahead[i - now]
            let done: Double
            switch state {
            case .past: done = direction * (value(on: ranges[i].upperBound) - startValue) - reached(before: i)
            case .current: done = direction * (currentValue - startValue) - reached(before: i)
            case .future: done = 0
            }
            return GoalSplit.Part(label: labels[i], range: ranges[i], planned: planned, original: original[i],
                                  done: max(0, done), state: state)
        }
        let behind = now < ranges.count ? original[..<now].reduce(0, +) - reached(before: now) : 0
        return GoalSplit(parts: parts, behind: behind)
    }

    static func isWhole(_ value: Double) -> Bool { value.rounded() == value }
}

// MARK: - Steps with dates

/// A goal's step with a date, for Today.
public struct DatedStep: Identifiable, Hashable, Sendable {
    public var goal: Goal
    public var step: Goal.Milestone
    public var due: LocalDate
    public var id: UUID { step.id }
}

extension Goals {
    /// Steps for Today: the nearest one ahead, and before it those whose day is today or already
    /// passed (the newest two, so old ones don't pile up).
    public static func stepsForToday(_ goals: [Goal], today: LocalDate) -> [DatedStep] {
        let open = goals.filter { !$0.isFinished && !$0.needsReview(on: today) }.flatMap { goal in
            goal.milestones.compactMap { step in
                step.isDone ? nil : step.dueOn.map { DatedStep(goal: goal, step: step, due: $0) }
            }
        }
        .sorted { ($0.due, $0.goal.title, $0.step.title) < ($1.due, $1.goal.title, $1.step.title) }
        return Array(open.filter { $0.due <= today }.suffix(2)) + Array(open.filter { $0.due > today }.prefix(1))
    }
}
