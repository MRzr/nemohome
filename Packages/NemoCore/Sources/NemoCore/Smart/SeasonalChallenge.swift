import Foundation

/// A themed household challenge for a season or holiday (Vánoce, Velikonoce, začátek prázdnin…).
/// It's offered on Today during its window; the household may accept it (its chores are added as
/// one-off tasks spread before the big day) or say "Teď ne".
public struct SeasonalChallenge: Identifiable, Hashable, Sendable {
    public struct Chore: Hashable, Sendable {
        public let title: String
        /// How many days before the big day it's planned.
        public let daysBefore: Int
        /// Part of a room name without accents ("kuch" → Kuchyň), to put it there if such a room exists.
        public let roomHint: String?

        public init(_ title: String, daysBefore: Int, room: String? = nil) {
            self.title = title
            self.daysBefore = daysBefore
            self.roomHint = room
        }
    }

    public let id: String
    public let emoji: String
    /// SF Symbol and two colours of the challenge's temporary room.
    public let symbol: String
    public let colors: [String]
    public let title: String
    public let intro: String
    /// When it is offered, as days before the big day.
    public let offerFrom: Int
    public let offerUntil: Int
    public let chores: [Chore]
    private let bigDay: @Sendable (Int) -> LocalDate

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }

    /// The big day in a given year (Christmas Eve, Easter Sunday, the first day of holidays…).
    public func day(in year: Int) -> LocalDate { bigDay(year) }

    /// The big day this window belongs to, if `today` is inside its offer window.
    public func activeDay(on today: LocalDate) -> LocalDate? {
        for year in [today.year, today.year + 1] {
            let big = day(in: year)
            let from = big.adding(days: -offerFrom), until = big.adding(days: -offerUntil)
            if !(today < from) && !(until < today) { return big }
        }
        return nil
    }

    /// Stable key for "accepted / not now" of this year's edition.
    public func key(on today: LocalDate) -> String? {
        activeDay(on: today).map { "\(id)-\($0.year)" }
    }

    /// When each chore lands: before the big day, never in the past.
    public func plan(on today: LocalDate) -> [(chore: Chore, date: LocalDate)] {
        guard let big = activeDay(on: today) else { return [] }
        return chores.map { chore in
            let date = big.adding(days: -chore.daysBefore)
            return (chore, date < today ? today : date)
        }
    }

    init(id: String, emoji: String, symbol: String, colors: [String], title: String, intro: String,
         offerFrom: Int, offerUntil: Int, chores: [Chore], bigDay: @escaping @Sendable (Int) -> LocalDate) {
        self.id = id
        self.emoji = emoji
        self.symbol = symbol
        self.colors = colors
        self.title = title
        self.intro = intro
        self.offerFrom = offerFrom
        self.offerUntil = offerUntil
        self.chores = chores
        self.bigDay = bigDay
    }

    /// Easter Sunday (Gregorian, anonymous algorithm).
    public static func easter(_ year: Int) -> LocalDate {
        let a = year % 19, b = year / 100, c = year % 100
        let d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = (h + l - 7 * m + 114) % 31 + 1
        return LocalDate(year, month, day)
    }

    public static let all: [SeasonalChallenge] = [
        SeasonalChallenge(
            id: "christmas", emoji: "🎄", symbol: "tree.fill", colors: ["#D64545", "#2E8B57"],
            title: "Vánoce s Nemem",
            intro: "Ať je doma na Štědrý den čisto, voňavo a nic nehoří na poslední chvíli.",
            offerFrom: 30, offerUntil: 5,
            chores: [
                .init("Vyklidit a umýt lednici", daysBefore: 6, room: "kuch"),
                .init("Vyčistit troubu na cukroví", daysBefore: 20, room: "kuch"),
                .init("Napéct cukroví", daysBefore: 14, room: "kuch"),
                .init("Umýt okna před Vánoci", daysBefore: 18),
                .init("Ozdobit byt a pověsit světýlka", daysBefore: 12, room: "obyv"),
                .init("Připravit místo pro stromeček", daysBefore: 4, room: "obyv"),
                .init("Vyprat a vyměnit povlečení", daysBefore: 3, room: "loz"),
                .init("Velký úklid před Štědrým dnem", daysBefore: 1),
            ],
            bigDay: { LocalDate($0, 12, 24) }),
        SeasonalChallenge(
            id: "easter", emoji: "🐣", symbol: "hare.fill", colors: ["#F7C948", "#9AD07F"],
            title: "Velikonoční jaro",
            intro: "Jarní provětrání a velikonoční výzdoba, než přijdou koledníci.",
            offerFrom: 21, offerUntil: 3,
            chores: [
                .init("Umýt okna a parapety", daysBefore: 10),
                .init("Vyprat záclony", daysBefore: 9),
                .init("Ozdobit byt na Velikonoce", daysBefore: 5, room: "obyv"),
                .init("Nabarvit vajíčka", daysBefore: 2, room: "kuch"),
                .init("Upéct mazanec nebo beránka", daysBefore: 1, room: "kuch"),
                .init("Uklidit balkon nebo terasu", daysBefore: 7, room: "balk"),
            ],
            bigDay: { SeasonalChallenge.easter($0) }),
        SeasonalChallenge(
            id: "spring", emoji: "🌷", symbol: "camera.macro", colors: ["#F48FB1", "#81C784"],
            title: "Jarní úklid",
            intro: "Svěží start: vyházet, co nepotřebujeme, a pustit dovnitř jaro.",
            offerFrom: 20, offerUntil: 2,
            chores: [
                .init("Probrat šatník a vyřadit oblečení", daysBefore: 14, room: "loz"),
                .init("Vyluxovat matrace a pod postelí", daysBefore: 12, room: "loz"),
                .init("Vyčistit digestoř a filtry", daysBefore: 10, room: "kuch"),
                .init("Odvápnit sprchu a baterie", daysBefore: 8, room: "koupel"),
                .init("Probrat lékárničku a spíž", daysBefore: 6),
                .init("Vyprat polštáře a deky", daysBefore: 3),
            ],
            bigDay: { LocalDate($0, 3, 31) }),
        SeasonalChallenge(
            id: "summer", emoji: "🏖️", symbol: "sun.max.fill", colors: ["#FFB74D", "#4FC3F7"],
            title: "Hurá na prázdniny",
            intro: "Připravit domov na léto a výlety, ať se po prázdninách vracíme do pohody.",
            offerFrom: 21, offerUntil: 1,
            chores: [
                .init("Vyčistit ventilátory a klimatizaci", daysBefore: 14),
                .init("Připravit balkon na léto", daysBefore: 12, room: "balk"),
                .init("Uklidit školní věci a aktovky", daysBefore: 0, room: "det"),
                .init("Zkontrolovat kufry a cestovní věci", daysBefore: 7),
                .init("Domluvit zalévání kytek na dovolenou", daysBefore: 5),
                .init("Vyklidit lednici před odjezdem", daysBefore: 2, room: "kuch"),
            ],
            bigDay: { LocalDate($0, 7, 1) }),
        SeasonalChallenge(
            id: "autumn", emoji: "🍂", symbol: "leaf.fill", colors: ["#E07B39", "#A1662F"],
            title: "Podzimní hnízdění",
            intro: "Útulno na zimu: teplo, pořádek a deky po ruce.",
            offerFrom: 20, offerUntil: 2,
            chores: [
                .init("Odvzdušnit radiátory", daysBefore: 12),
                .init("Vyndat zimní oblečení a deky", daysBefore: 10, room: "loz"),
                .init("Uklidit balkon na zimu", daysBefore: 8, room: "balk"),
                .init("Vyměnit baterie v hlásičích", daysBefore: 6),
                .init("Vyprat a uklidit letní věci", daysBefore: 4),
            ],
            bigDay: { LocalDate($0, 10, 31) }),
    ]

    /// The challenge to offer today: active, not answered, and not already taken by someone else
    /// in the household (most of its chores exist).
    public static func offer(on today: LocalDate, answered: Set<String>, existingTitles: Set<String>,
                             rooms: [Room] = []) -> SeasonalChallenge? {
        // Only one challenge at a time.
        if rooms.contains(where: { $0.isActiveChallenge(on: today) }) { return nil }
        return all.first { challenge in
            guard let key = challenge.key(on: today), !answered.contains(key) else { return false }
            let taken = challenge.chores.filter { existingTitles.contains($0.title.lowercased()) }.count
            return taken * 2 < challenge.chores.count
        }
    }

    public static func byID(_ id: String?) -> SeasonalChallenge? { all.first { $0.id == id } }

    /// Who took part in a challenge room: the chores' assignees (a chore with nobody assigned,
    /// from before 0.17.2, belongs to whoever accepted it).
    public static func participants(of room: Room, planner: Planner) -> Set<UUID> {
        var people = Set<UUID>()
        for task in planner.tasks where task.roomID == room.id && !task.isDeleted {
            if task.assigneeIDs.isEmpty, let creator = task.createdBy { people.insert(creator) }
            people.formUnion(task.assigneeIDs)
        }
        return people
    }

    /// A second person accepts the same challenge: they are added to every chore in its room,
    /// so whoever accepted it has the chores (one person alone, or both).
    public static func join(_ room: Room, member: UUID, planner: inout Planner, today: LocalDate) throws {
        for task in planner.tasks where task.roomID == room.id && !task.isDeleted {
            var updated = task
            if updated.assigneeIDs.isEmpty, let creator = updated.createdBy { updated.assigneeIDs = [creator] }
            guard !updated.assigneeIDs.contains(member) else {
                if updated != task { try planner.updateTask(updated, today: today, by: member) }
                continue
            }
            updated.assigneeIDs.append(member)
            try planner.updateTask(updated, today: today, by: member)
        }
    }

    /// How a challenge room is doing: chores done of all, and whether it's complete.
    public static func progress(of room: Room, planner: Planner) -> (done: Int, total: Int, skipped: Int) {
        let ids = Set(planner.tasks.filter { $0.roomID == room.id && !$0.isDeleted }.map(\.id))
        let occs = planner.occurrences.filter { ids.contains($0.taskID) }
        return (occs.filter { $0.status == .done }.count, occs.count, occs.filter { $0.status == .skipped }.count)
    }

    /// Completed challenges (every chore done before the room closed), for the aquarium bonus.
    public static func completed(rooms: [Room], planner: Planner) -> [SeasonalChallenge] {
        rooms.compactMap { room in
            guard room.isChallenge, let challenge = byID(room.challengeID) else { return nil }
            let p = progress(of: room, planner: planner)
            return p.total > 0 && p.done == p.total ? challenge : nil
        }
    }
}
