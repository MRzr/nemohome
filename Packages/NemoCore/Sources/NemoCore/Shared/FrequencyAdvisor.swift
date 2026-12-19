import Foundation

/// "Tohle pořád odkládáš – nechceš to dělat méně často?"
public struct FrequencySuggestion: Identifiable, Hashable, Sendable {
    public var id: String { key }
    public let taskID: UUID
    public let title: String
    public let current: ChoreInterval
    public let suggested: ChoreInterval
    /// How many recent times it was postponed or skipped.
    public let delayedCount: Int
    /// Remembering a dismissal: the same task with the same interval isn't suggested again.
    public var key: String { "\(taskID.uuidString)|\(current.count)\(current.unit.rawValue)" }

    /// "Za poslední 3 měsíce 4× odloženo nebo přeskočeno."
    public var czechReason: String {
        "Za poslední 3 měsíce \(delayedCount)× odloženo nebo přeskočeno. Ve skutečnosti to děláte zhruba "
            + suggested.czech.lowercased() + "."
    }
}

/// Watches how recurring tasks are really done and suggests a calmer interval for the ones
/// that keep getting postponed or skipped.
public enum FrequencyAdvisor {
    public static let windowDays = 90

    public static func suggestions(planner: Planner, today: LocalDate,
                                   dismissed: Set<String> = []) -> [FrequencySuggestion] {
        let since = today.adding(days: -windowDays)
        var result: [FrequencySuggestion] = []
        for task in planner.activeTasks {
            guard let rule = task.recurrence else { continue }
            let current = ChoreInterval(rule: rule)
            let currentDays = days(of: current)

            let recent = planner.occurrences.filter { $0.taskID == task.id && $0.scheduledDate >= since && $0.scheduledDate <= today }
            var delayed = 0
            var gaps: [Int] = []
            for occ in recent {
                switch occ.status {
                case .done:
                    let doneOn = occ.closedAt.map { LocalDate(date: $0) } ?? occ.effectiveDate
                    let late = max(0, occ.scheduledDate.days(until: doneOn))
                    if occ.postponeCount > 0 || late > max(1, currentDays / 4) { delayed += 1 }
                    gaps.append(currentDays + late)
                case .skipped:
                    delayed += 1
                    gaps.append(currentDays * 2)
                case .scheduled:
                    // Still open: counts only if it was pushed already.
                    guard occ.postponeCount > 0 || occ.effectiveDate < today else { continue }
                    delayed += 1
                    gaps.append(currentDays + max(0, occ.scheduledDate.days(until: max(occ.effectiveDate, today))))
                }
            }
            // Needs a pattern, not one bad week: at least 3 delays and at least half of the times.
            guard delayed >= 3, delayed * 2 >= gaps.count, !gaps.isEmpty else { continue }
            let average = Double(gaps.reduce(0, +)) / Double(gaps.count)
            guard average >= Double(currentDays) * 1.3 else { continue }
            let suggested = interval(forDays: Int(average.rounded()))
            guard days(of: suggested) > currentDays else { continue }
            let suggestion = FrequencySuggestion(taskID: task.id, title: task.title, current: current,
                                                 suggested: suggested, delayedCount: delayed)
            if !dismissed.contains(suggestion.key) { result.append(suggestion) }
        }
        return result.sorted { $0.delayedCount > $1.delayedCount }
    }

    static func days(of interval: ChoreInterval) -> Int {
        switch interval.unit {
        case .days: interval.count
        case .weeks: interval.count * 7
        case .months: interval.count * 30
        case .years: interval.count * 365
        }
    }

    /// A friendly interval near `days`: days up to 10, then weeks, months, years.
    public static func interval(forDays days: Int) -> ChoreInterval {
        switch days {
        case ..<11: return ChoreInterval(max(1, days), .days)
        case ..<56: return ChoreInterval(Int((Double(days) / 7).rounded()), .weeks)
        case ..<330: return ChoreInterval(Int((Double(days) / 30).rounded()), .months)
        default: return ChoreInterval(Int((Double(days) / 365).rounded()), .years)
        }
    }
}
