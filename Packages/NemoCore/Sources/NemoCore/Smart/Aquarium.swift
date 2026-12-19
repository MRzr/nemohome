import Foundation

/// Nemo's aquarium on the Statistics tab. It grows with what you do: household chores plant
/// seaweed and coral, habit check-ins bring new fish friends, collected shells lie on the sand
/// and badges add treasures. It also needs care: when nothing gets done for a few days the water
/// clouds over, algae grow, plants droop and the fish hide; doing things again cleans it up.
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
    /// 0…1, how well cared for it is now (1 = sparkling, 0 = murky and sad).
    public var health: Double
    /// Days since the last chore or habit check-in (0 = something today, or never started).
    public var daysIdle: Int

    public enum Mood: Sendable { case sparkling, fine, cloudy, murky }
    public var mood: Mood {
        switch health {
        case 0.75...: .sparkling
        case 0.45..<0.75: .fine
        case 0.2..<0.45: .cloudy
        default: .murky
        }
    }
    /// Friends that dare to swim out (the rest hide when the water is murky).
    public var visibleFriends: [Friend] {
        guard !friends.isEmpty else { return [] }
        let share = max(0.25, min(1, health + 0.25))
        return Array(friends.prefix(max(1, Int((Double(friends.count) * share).rounded(.up)))))
    }
    /// The aquarium's level, 1… (sum of everything in it).
    public var level: Int
    /// What's coming next, e.g. ("🌿 Další rostlinka", 2, "úkoly doma").
    public var next: [(title: String, remaining: Int, unit: String)]

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.plants == rhs.plants && lhs.friends == rhs.friends && lhs.shellsOnSand == rhs.shellsOnSand
            && lhs.treasures == rhs.treasures && lhs.liveliness == rhs.liveliness && lhs.level == rhs.level
            && lhs.health == rhs.health && lhs.daysIdle == rhs.daysIdle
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

    /// Days on vacation don't count as neglect.
    public static func build(planner: Planner, memberID: UUID?, today: LocalDate, vacation: Vacation? = nil) -> AquariumState {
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

        // Care: the last day anything was done, and how much this week.
        let activeDays = homeDone.compactMap { $0.closedAt.map { LocalDate(date: $0) } } + habitsDone.map(\.date)
        let lastActive = activeDays.filter { !(today < $0) }.max()
        let daysIdle = lastActive.map { last in
            last == today ? 0 : last.adding(days: 1).through(today).filter { vacation?.contains($0) != true }.count
        } ?? 0
        var health = lastActive == nil ? 1 : min(1, 0.35 + Double(weekHome + weekHabits) / 10)
        if daysIdle >= 2 { health -= Double(daysIdle - 1) * 0.2 }
        health = max(0, min(1, health))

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
        if daysIdle >= 2 {
            next.insert(("🫧 Vyčistit vodu", 1, "splněný úkol nebo návyk"), at: 0)
        }
        return AquariumState(plants: plants, friends: friends, shellsOnSand: shellsOnSand, treasures: treasures,
                             liveliness: liveliness, health: health, daysIdle: daysIdle,
                             level: 1 + plants.count + friends.count + shellsOnSand + treasures.count,
                             next: next)
    }
}
