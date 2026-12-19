import Foundation

/// CSV export of the full history (tasks and habits), for the Statistics "Export" button.
public enum CSVExport {
    public static func history(planner: Planner, rooms: [Room], members: [HouseholdMember]) -> String {
        let roomNames = Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0.name) })
        let memberNames = Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0.displayName) })
        var lines = ["typ;nazev;mistnost;planovano;zobrazeno;stav;kdo;odlozeno;poznamka"]
        for occ in planner.occurrences.sorted(by: { $0.scheduledDate < $1.scheduledDate }) {
            let task = planner.task(occ.taskID)
            let type = task?.kind == .home ? "domacnost" : "ukol"
            let status: String
            switch occ.status {
            case .done: status = "splneno"
            case .skipped: status = "preskoceno"
            case .scheduled: status = occ.effectiveDate < LocalDate.today() ? "po_terminu" : "naplanovano"
            }
            lines.append(row([type, task?.title ?? occ.titleSnapshot, task?.roomID.flatMap { roomNames[$0] } ?? "",
                              "\(occ.scheduledDate)", "\(occ.effectiveDate)", status,
                              occ.closedBy.flatMap { memberNames[$0] } ?? "", "\(occ.postponeCount)", occ.note]))
        }
        let habitNames = Dictionary(uniqueKeysWithValues: planner.habits.map { ($0.id, $0.name) })
        for c in planner.habitCompletions.sorted(by: { $0.date < $1.date }) {
            let status: String
            switch c.status {
            case .done: status = "splneno"
            case .skipped: status = "preskoceno"
            case .missed: status = "nesplneno"
            }
            lines.append(row(["navyk", habitNames[c.habitID] ?? "", "", "\(c.date)", "\(c.date)", status, "", "0", c.note]))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func row(_ fields: [String]) -> String {
        fields.map { field in
            if field.contains(";") || field.contains("\"") || field.contains("\n") {
                return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
            }
            return field
        }.joined(separator: ";")
    }
}
