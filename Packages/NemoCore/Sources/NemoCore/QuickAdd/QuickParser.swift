import Foundation

/// Understands short Czech phrases typed into Quick Add, e.g.
/// "vyčistit troubu každé 2 měsíce kuchyně", "koupit dárek zítra 18:00", "zavolat na úřad pondělí !".
public struct QuickParser: Sendable {
    public struct Result: Equatable, Sendable {
        public var title: String
        public var date: LocalDate?
        public var time: TimeOfDay?
        public var rule: RecurrenceRule?
        public var roomName: String?
        public var priority: Priority?
    }

    public var roomNames: [String]

    public init(roomNames: [String]) {
        self.roomNames = roomNames
    }

    public func parse(_ input: String, today: LocalDate) -> Result {
        var text = " " + input.trimmingCharacters(in: .whitespaces) + " "
        var result = Result(title: "")

        func take(_ pattern: String) -> [String]? {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
            let range = NSRange(text.startIndex..., in: text)
            guard let match = regex.firstMatch(in: text, range: range) else { return nil }
            var groups: [String] = []
            for i in 0..<match.numberOfRanges {
                if let r = Range(match.range(at: i), in: text) { groups.append(String(text[r])) } else { groups.append("") }
            }
            if let whole = Range(match.range, in: text) { text.replaceSubrange(whole, with: " ") }
            return groups
        }

        // Priority
        if take(#"\s!{1,3}(?=\s)"#) != nil { result.priority = .high }

        // Time: "18:00", "v 9:30", "v 18h"
        if let g = take(#"\s(?:v\s)?(\d{1,2})[:.](\d{2})(?=\s)"#), let h = Int(g[1]), let m = Int(g[2]), h < 24, m < 60 {
            result.time = TimeOfDay(h, m)
        } else if let g = take(#"\sv\s(\d{1,2})\s?h(?=\s)"#), let h = Int(g[1]), h < 24 {
            result.time = TimeOfDay(h, 0)
        }

        // Recurrence
        let start = today
        var namedWeekday = false
        if take(#"\s(každý|denně|každej)\s+den(?=\s)|\sdenně(?=\s)"#) != nil {
            result.rule = .everyDay(from: start)
        } else if let g = take(#"\s(\d+)\s*[×x]\s*týdně(?=\s)"#), let n = Int(g[1]) {
            result.rule = RecurrenceRule(frequency: .timesPerWeek(min(7, max(1, n))), startDate: start)
        } else if let g = take(#"\s(\d+)\s*[×x]\s*měsíčně(?=\s)"#), let n = Int(g[1]) {
            result.rule = RecurrenceRule(frequency: .timesPerMonth(min(31, max(1, n))), startDate: start)
        } else if let g = take(#"\s(?:každých|každé|jednou\s+za)\s+(\d+)\s+(dn[íy]|týdn[ůy]|týdny|měsíc[eů]|měsíců|rok[yů]|let)(?=\s)"#),
                  let n = Int(g[1]) {
            result.rule = rule(every: n, unit: g[2], start: start)
        } else if let g = take(#"\s(?:každý|jednou)\s+(týden|měsíc|rok)(?=\s)|\s(týdně|měsíčně|ročně)(?=\s)"#) {
            let unit = g[1].isEmpty ? g[2] : g[1]
            result.rule = rule(every: 1, unit: unit, start: start)
        } else if let g = take(#"\s(?:každé|každý|každou)\s+(pondělí|úterý|středu|středa|čtvrtek|pátek|sobotu|sobota|neděli|neděle)(?=\s)"#),
                  let day = weekday(g[1]) {
            result.rule = .weekly(on: [day], from: start)
            namedWeekday = true
        }

        // Date
        if take(#"\s(dnes|dneska)(?=\s)"#) != nil {
            result.date = today
        } else if take(#"\spozítří(?=\s)"#) != nil {
            result.date = today.adding(days: 2)
        } else if take(#"\szítra(?=\s)"#) != nil {
            result.date = today.adding(days: 1)
        } else if let g = take(#"\s(?:v\s|ve\s)?(pondělí|úterý|středu|středa|čtvrtek|pátek|sobotu|sobota|neděli|neděle)(?=\s)"#),
                  let day = weekday(g[1]) {
            let shift = (day.rawValue - today.weekday.rawValue + 7) % 7
            result.date = today.adding(days: shift == 0 ? 7 : shift)
        } else if let g = take(#"\s(\d{1,2})\.\s?(\d{1,2})\.(\d{4})?(?=\s)"#), let d = Int(g[1]), let m = Int(g[2]),
                  (1...12).contains(m), (1...31).contains(d) {
            var year = Int(g[3]) ?? today.year
            if Int(g[3]) == nil && LocalDate(year, m, min(d, LocalDate.daysInMonth(year: year, month: m))) < today { year += 1 }
            result.date = LocalDate(year, m, min(d, LocalDate.daysInMonth(year: year, month: m)))
        }
        if var rule = result.rule, let date = result.date {
            rule.startDate = date
            // "every week/2 weeks" without a named day follows the chosen date's weekday.
            if !namedWeekday, case .weekly(let n, _) = rule.frequency {
                rule.frequency = .weekly(interval: n, weekdays: [date.weekday])
            }
            if case .monthly(let n, .day) = rule.frequency {
                rule.frequency = .monthly(interval: n, day: .day(date.day))
            }
            result.rule = rule
        }

        // Room: longest name first, matched as a whole word, also in common Czech forms.
        let lower = text.lowercased()
        for name in roomNames.sorted(by: { $0.count > $1.count }) {
            let base = name.lowercased()
            let stem = base.count > 4 ? String(base.dropLast()) : base
            if let range = lower.range(of: " " + base + " ") ?? lower.range(of: " v " + stem) ?? lower.range(of: " " + stem) {
                result.roomName = name
                // Remove the matched word(s) up to the next space.
                let startIdx = range.lowerBound
                var endIdx = range.upperBound
                while endIdx < lower.endIndex, lower[endIdx] != " " { endIdx = lower.index(after: endIdx) }
                let offsetStart = lower.distance(from: lower.startIndex, to: startIdx)
                let offsetEnd = lower.distance(from: lower.startIndex, to: endIdx)
                let s = text.index(text.startIndex, offsetBy: offsetStart)
                let e = text.index(text.startIndex, offsetBy: offsetEnd)
                text.replaceSubrange(s..<e, with: " ")
                break
            }
        }

        result.title = text.split(separator: " ").joined(separator: " ")
        if let first = result.title.first {
            result.title = first.uppercased() + result.title.dropFirst()
        }
        return result
    }

    private func rule(every n: Int, unit: String, start: LocalDate) -> RecurrenceRule {
        let n = max(1, n)
        let u = unit.lowercased()
        if u.hasPrefix("dn") || u == "den" { return .everyDays(n, from: start) }
        if u.hasPrefix("týd") { return .weekly(on: [start.weekday], every: n, from: start) }
        if u.hasPrefix("měs") { return .monthly(every: n, day: .day(start.day), from: start) }
        if u.hasPrefix("rok") || u == "let" || u == "ročně" {
            return .monthly(every: 12 * n, day: .day(start.day), from: start)
        }
        return .everyDay(from: start)
    }

    private func weekday(_ word: String) -> Weekday? {
        switch word.lowercased() {
        case "pondělí": return .monday
        case "úterý": return .tuesday
        case "středa", "středu": return .wednesday
        case "čtvrtek": return .thursday
        case "pátek": return .friday
        case "sobota", "sobotu": return .saturday
        case "neděle", "neděli": return .sunday
        default: return nil
        }
    }
}
