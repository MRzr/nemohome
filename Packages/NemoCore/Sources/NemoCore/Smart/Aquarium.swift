import Foundation

/// Nemo's aquarium on the Statistics tab. It grows with what you do: household chores plant
/// seaweed and coral, habit check-ins bring new fish friends, collected shells lie on the sand
/// and badges add treasures. This week's activity sets how lively it is (bubbles), never takes
/// anything away.
public struct AquariumState: Hashable, Sendable {
    public enum Plant: String, CaseIterable, Sendable { case seaweed, kelp, coral, anemone, grass, fan }
    public struct Friend: Hashable, Sendable {
        public let emoji: String
        public let name: String
    }

    public var plants: [Plant]
    public var friends: [Friend]
    public var shellsOnSand: Int
    public var treasures: [String]
    /// 0…1, how busy this week was (more bubbles, livelier fish).
    public var liveliness: Double
    /// The aquarium's level, 1… (sum of everything in it).
    public var level: Int
    /// What's coming next, e.g. ("🌿 Další rostlinka", 2, "úkoly doma").
    public var next: [(title: String, remaining: Int, unit: String)]

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.plants == rhs.plants && lhs.friends == rhs.friends && lhs.shellsOnSand == rhs.shellsOnSand
            && lhs.treasures == rhs.treasures && lhs.liveliness == rhs.liveliness && lhs.level == rhs.level
    }
    public func hash(into hasher: inout Hasher) { hasher.combine(level); hasher.combine(shellsOnSand) }
}

public enum Aquarium {
    public static let homePerPlant = 5
    public static let habitsPerFriend = 10
    public static let shellsPerShell = 10
    public static let maxPlants = 12
    public static let maxShells = 12

    public static let friendsInOrder: [AquariumState.Friend] = [
        .init(emoji: "🐟", name: "Rybka Modrinka"),
        .init(emoji: "🐡", name: "Ježík Bublík"),
        .init(emoji: "🦐", name: "Krevetka Šmudla"),
        .init(emoji: "🐠", name: "Pruhovaná Dora"),
        .init(emoji: "🦀", name: "Krabík Kleštička"),
        .init(emoji: "🐙", name: "Chobotnička Osmička"),
        .init(emoji: "🐢", name: "Želva Pomalinka"),
        .init(emoji: "🪼", name: "Medúzka Světluška"),
        .init(emoji: "🐬", name: "Delfínek Skokan"),
        .init(emoji: "🐳", name: "Velrybka Fontánka"),
    ]

    public static func build(planner: Planner, memberID: UUID?, today: LocalDate) -> AquariumState {
        let homeDone = planner.occurrences.filter { occ in
            occ.status == .done && (occ.closedBy == nil || occ.closedBy == memberID)
                && planner.task(occ.taskID)?.kind == .home
        }
        let habitsDone = planner.habitCompletions.filter { $0.status == .done }
        let shells = Rewards.shells(planner: planner, memberID: memberID)
        let badges = Rewards.badges(planner: planner, memberID: memberID, today: today)

        let plantCount = min(maxPlants, homeDone.count / homePerPlant)
        let plants = (0..<plantCount).map { AquariumState.Plant.allCases[$0 % AquariumState.Plant.allCases.count] }
        let friendCount = min(friendsInOrder.count, habitsDone.count / habitsPerFriend)
        let friends = Array(friendsInOrder.prefix(friendCount))
        let shellsOnSand = min(maxShells, shells / shellsPerShell)
        let treasureFor: [String: String] = ["first": "⭐️", "shells50": "💎", "shells200": "👑", "streak7": "🏮",
                                              "streak30": "🏰", "home25": "🪸", "rooms5": "⚓️", "ontime10": "🧭"]
        let treasures = badges.filter(\.isEarned).compactMap { treasureFor[$0.id] }

        // This week: chores and habit check-ins in the last 7 days.
        let weekStart = today.adding(days: -6)
        let weekHome = homeDone.filter { occ in
            guard let closed = occ.closedAt else { return false }
            let day = LocalDate(date: closed)
            return !(day < weekStart) && !(today < day)
        }.count
        let weekHabits = habitsDone.filter { !($0.date < weekStart) && !(today < $0.date) }.count
        let liveliness = min(1, Double(weekHome + weekHabits) / 20)

        var next: [(String, Int, String)] = []
        if plantCount < maxPlants {
            let left = homePerPlant - homeDone.count % homePerPlant
            next.append(("🌿 Další rostlinka", left, Czech.plural(left, "úkol doma", "úkoly doma", "úkolů doma")))
        }
        if friendCount < friendsInOrder.count {
            let left = habitsPerFriend - habitsDone.count % habitsPerFriend
            next.append(("\(friendsInOrder[friendCount].emoji) \(friendsInOrder[friendCount].name)", left,
                         Czech.plural(left, "splněný návyk", "splněné návyky", "splněných návyků")))
        }
        if shellsOnSand < maxShells {
            let left = shellsPerShell - shells % shellsPerShell
            next.append(("🐚 Mušle na dno", left, Czech.plural(left, "mušle", "mušle", "mušlí")))
        }
        return AquariumState(plants: plants, friends: friends, shellsOnSand: shellsOnSand, treasures: treasures,
                             liveliness: liveliness,
                             level: 1 + plants.count + friends.count + shellsOnSand + treasures.count,
                             next: next)
    }
}
