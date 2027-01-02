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

    /// Each completed seasonal challenge counts like this many household chores (extra plants).
    public static let challengeBonus = 10
    /// What not doing a chore or habit costs the water. Skipping a habit or a seasonal-challenge
    /// chore costs a quarter of it; skipping an ordinary household chore ("not needed now") costs nothing.
    public static let missedChorePenalty = 0.08
    public static let missedHabitPenalty = 0.04
    public static let skipShare = 0.25
    /// A chore clouds the water only once it has been left undone this many days past its date
    /// (her rule; postponed chores have a new date, so they never count).
    public static let choreGraceDays = 7
    /// …and stops counting after this many days, so one forgotten chore doesn't sink the tank for good.
    public static let choreLookbackDays = 21
    /// A goal check-in this week freshens the water by this much (each, up to `maxCheckInBoost`).
    public static let checkInBoost = 0.1
    public static let maxCheckInBoost = 0.3

    /// What an achieved goal is worth (in household chores, i.e. plants): the longer the goal, the more.
    /// Half for "Napůl", nothing for "Nevyšlo".
    public static func goalBonus(_ goal: Goal) -> Int {
        let full: Int
        switch goal.horizon {
        case .month: full = 5
        case .quarter: full = 12
        case .year: full = 30
        }
        switch goal.outcome {
        case .achieved: return full
        case .partly: return full / 2
        default: return 0
        }
    }

    /// The treasure an achieved goal leaves in the tank.
    public static func goalTreasure(_ goal: Goal) -> String? {
        guard goal.outcome == .achieved else { return nil }
        switch goal.horizon {
        case .month: return "🎖️"
        case .quarter: return "🥇"
        case .year: return "🏆"
        }
    }

    /// Days on vacation don't count as neglect. Completed seasonal challenges add their emoji as a
    /// treasure and count extra towards plants.
    public static func build(planner: Planner, memberID: UUID?, today: LocalDate, vacation: Vacation? = nil,
                             completedChallenges: [SeasonalChallenge] = [],
                             challengeRoomIDs: Set<UUID> = [], goals: [Goal] = []) -> AquariumState {
        let homeDone = planner.occurrences.filter { occ in
            occ.status == .done && (occ.closedBy == nil || occ.closedBy == memberID)
                && planner.task(occ.taskID)?.kind == .home
        }
        let habitsDone = planner.habitCompletions.filter { $0.status == .done }
        let shells = Rewards.shells(planner: planner, memberID: memberID)
        let badges = Rewards.badges(planner: planner, memberID: memberID, today: today)

        // Goals: mine and the household's. Achieved ones count extra (a year's goal the most).
        let myGoals = goals.filter { $0.shared || $0.ownerID == nil || $0.ownerID == memberID }
        let goalScore = myGoals.map(goalBonus).reduce(0, +)
        let checkInDays = myGoals.flatMap { $0.checkIns.map(\.date) }
        let homeScore = homeDone.count + completedChallenges.count * challengeBonus + goalScore
        let plantCount = min(maxPlants, homeScore / homePerPlant)
        let plants = (0..<plantCount).map { AquariumState.Plant.allCases[$0 % AquariumState.Plant.allCases.count] }
        let friendCount = min(friendsInOrder.count, habitsDone.count / habitsPerFriend)
        let friends = Array(friendsInOrder.prefix(friendCount))
        let shellsOnSand = min(maxShells, shells / shellsPerShell)
        let treasureFor: [String: String] = ["first": "⭐️", "shells50": "💎", "shells200": "👑", "streak7": "🏮",
                                              "streak30": "🏰", "home25": "🪸", "rooms5": "⚓️", "ontime10": "🧭"]
        let treasures = badges.filter(\.isEarned).compactMap { treasureFor[$0.id] } + completedChallenges.map(\.emoji)
            + myGoals.compactMap(goalTreasure)

        // This week: chores and habit check-ins in the last 7 days.
        let weekStart = today.adding(days: -6)
        let weekHome = homeDone.filter { occ in
            guard let closed = occ.closedAt else { return false }
            let day = LocalDate(date: closed)
            return !(day < weekStart) && !(today < day)
        }.count
        let weekHabits = habitsDone.filter { !($0.date < weekStart) && !(today < $0.date) }.count
        let weekCheckIns = checkInDays.filter { !($0 < weekStart) && !(today < $0) }.count
        let liveliness = min(1, Double(weekHome + weekHabits + weekCheckIns * 2) / 20)

        // Care: the last day anything was done, and how much this week.
        let activeDays = homeDone.compactMap { $0.closedAt.map { LocalDate(date: $0) } } + habitsDone.map(\.date) + checkInDays
        let lastActive = activeDays.filter { !(today < $0) }.max()
        let daysIdle = lastActive.map { last in
            last == today ? 0 : last.adding(days: 1).through(today).filter { vacation?.contains($0) != true }.count
        } ?? 0
        var health = lastActive == nil ? 1 : min(1, 0.35 + Double(weekHome + weekHabits) / 10)
        // Check-ins on goals (once a week or month) keep the water fresh too.
        health += min(maxCheckInBoost, Double(weekCheckIns) * checkInBoost)
        // A goal achieved in the last two weeks makes the whole tank sparkle (the longer the goal, the more).
        for goal in myGoals where goal.outcome == .achieved && goal.endsOn.adding(days: 14) >= today {
            health += goal.horizon == .year ? 0.3 : (goal.horizon == .quarter ? 0.15 : 0.08)
        }
        if daysIdle >= 2 { health -= Double(daysIdle - 1) * 0.2 }
        // Chores left undone for a few days past their date and habits missed in the last week
        // cloud the water; skipped habits and
        // challenge chores a quarter as much, skipped household chores not at all.
        if lastActive != nil {
            let yesterday = today.adding(days: -1)
            let counted = weekStart.through(yesterday).filter { vacation?.contains($0) != true }
            let countedSet = Set(counted)
            func mine(_ occ: TaskOccurrence) -> Bool {
                guard let task = planner.task(occ.taskID), task.kind == .home, !task.isDeleted else { return false }
                return task.assigneeIDs.isEmpty || memberID.map { planner.assigneeIDs(for: occ).contains($0) } ?? true
            }
            let lateFrom = today.adding(days: -(choreLookbackDays - 1))
            let lateUntil = today.adding(days: -choreGraceDays)
            let missedChores = planner.occurrences.filter { occ in
                guard occ.isOpen, !occ.isUndated, mine(occ) else { return false }
                let day = occ.effectiveDate
                return !(day < lateFrom) && !(lateUntil < day) && vacation?.contains(day) != true
            }.count
            let skippedChores = planner.occurrences.filter { occ in
                guard occ.status == .skipped, let closed = occ.closedAt, mine(occ),
                      let room = planner.task(occ.taskID)?.roomID, challengeRoomIDs.contains(room) else { return false }
                return countedSet.contains(LocalDate(date: closed))
            }.count
            var missedHabits = 0, skippedHabits = 0
            for habit in planner.habits where !habit.isArchived {
                for day in counted {
                    switch HabitStats.status(of: habit, on: day, today: today, completions: planner.habitCompletions) {
                    case .missed: missedHabits += 1
                    case .skipped: skippedHabits += 1
                    default: break
                    }
                }
            }
            health -= Double(missedChores) * missedChorePenalty + Double(missedHabits) * missedHabitPenalty
            health -= (Double(skippedChores) * missedChorePenalty + Double(skippedHabits) * missedHabitPenalty) * skipShare
        }
        health = max(0, min(1, health))

        var next: [(String, Int, String)] = []
        if plantCount < maxPlants {
            let left = homePerPlant - homeScore % homePerPlant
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
