//
//  WeeklyChallenges.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 31/12/2026.
//

import Foundation

// One of the four challenges of a week, with the player's progress.
struct WeeklyChallenge: Identifiable, Hashable {
    // Unique for the week, e.g. "2026-W52.categoryGames". Saved once the reward is given.
    let id: String
    let weekID: String
    let kind: WeeklyChallengeKind
    let title: String
    let target: Int
    let progress: Int
    let rewardXP: Int

    var icon: String { kind.icon }
    var isComplete: Bool { progress >= target }
    var fraction: Double { target == 0 ? 1 : min(1, Double(progress) / Double(target)) }
}

// The types of challenge. Each one has several targets, and some pick a category or a
// mini-game too, so there are far more challenges than types.
enum WeeklyChallengeKind: String, CaseIterable, Hashable {
    // Can be done alone.
    case playGames, correctAnswers, activeDays, dayStreak, everyCategory, categoryGames
    case categoryCorrect, atlasGames, atlasCorrect, miniGames, oneMiniGame, practiceQuizzes
    case perfectGames, accurateGames, categoryAccuracy, personalBests, earnXP, longGames
    case bigScores, busyDays, weekend, timeOfDay, bestDay, twoCategories
    // Need a multiplayer or tournament match.
    case rankedGames, rankedWins, podiums, rankedCorrect, opponents, rankedXP
    case rankedCategories, rankedAccuracy

    var isRanked: Bool {
        switch self {
        case .rankedGames, .rankedWins, .podiums, .rankedCorrect, .opponents, .rankedXP,
             .rankedCategories, .rankedAccuracy: true
        default: false
        }
    }

    // The targets to pick from, easiest first. A harder target gives more xp.
    var targets: [Int] {
        switch self {
        case .playGames: [12, 15, 18, 20]
        case .correctAnswers: [120, 150, 180, 200]
        case .activeDays: [4, 5, 6]
        case .dayStreak: [3, 4, 5]
        case .everyCategory: [1, 2, 3]
        case .categoryGames: [5, 6, 8]
        case .categoryCorrect: [40, 50, 60]
        case .atlasGames: [5, 6, 8]
        case .atlasCorrect: [50, 60, 80]
        case .miniGames: [5, 6, 8]
        case .oneMiniGame: [3, 4, 5]
        case .practiceQuizzes: [4, 5, 6]
        case .perfectGames: [2, 3, 4]
        case .accurateGames: [8, 6, 4]
        case .categoryAccuracy: [3, 4, 5]
        case .personalBests: [2, 3, 4]
        case .earnXP: [600, 800, 1000]
        case .longGames: [6, 8, 10]
        case .bigScores: [4, 5, 6]
        case .busyDays: [2, 3, 4]
        case .weekend: [4, 5, 6]
        case .timeOfDay: [3, 4, 5]
        case .bestDay: [40, 50, 60]
        // Split between the two categories, so always even.
        case .twoCategories: [6, 8, 10]
        case .rankedGames: [5, 6, 8]
        case .rankedWins: [2, 3, 4]
        case .podiums: [3, 4, 5]
        case .rankedCorrect: [40, 60, 80]
        case .opponents: [6, 8, 10]
        case .rankedXP: [400, 500, 600]
        case .rankedCategories: [2, 3, 4]
        case .rankedAccuracy: [2, 3, 4]
        }
    }

    // How many different challenges this type can make.
    var variantCount: Int {
        switch self {
        case .categoryGames, .categoryCorrect, .categoryAccuracy: targets.count * CategoryToken.allCases.count
        case .twoCategories: targets.count * 10
        case .oneMiniGame: targets.count * 3
        case .timeOfDay: targets.count * 2
        default: targets.count
        }
    }

    var icon: String {
        switch self {
        case .playGames: "gamecontroller"
        case .correctAnswers: "checkmark.circle"
        case .activeDays: "calendar"
        case .dayStreak: "flame"
        case .everyCategory: "globe"
        case .categoryGames, .twoCategories: "square.grid.2x2"
        case .categoryCorrect: "checklist"
        case .atlasGames, .atlasCorrect: "cpu"
        case .miniGames, .oneMiniGame: "puzzlepiece"
        case .practiceQuizzes: "list.bullet.rectangle"
        case .perfectGames: "checkmark.seal"
        case .accurateGames, .categoryAccuracy, .rankedAccuracy: "scope"
        case .personalBests: "star"
        case .earnXP, .rankedXP: "sparkles"
        case .longGames: "timer"
        case .bigScores: "bolt"
        case .busyDays: "calendar.badge.plus"
        case .weekend: "sun.max"
        case .timeOfDay: "clock"
        case .bestDay: "chart.line.uptrend.xyaxis"
        case .rankedGames: "person.2"
        case .rankedWins: "trophy"
        case .podiums: "medal"
        case .rankedCorrect: "person.2.badge.gearshape"
        case .opponents: "person.3"
        case .rankedCategories: "square.grid.3x3"
        }
    }
}

// Picks the four challenges of a week and works out the progress from the history.
// Pure and seeded by the week, so every player gets the same four and it can be unit tested.
enum WeeklyChallenges {
    static let perWeek = 4
    // Extra xp for finishing all four in the same week.
    static let sweepBonusXP = 200
    static let sweepID = "sweep"

    static let soloKinds = WeeklyChallengeKind.allCases.filter { !$0.isRanked }
    static let rankedKinds = WeeklyChallengeKind.allCases.filter(\.isRanked)
    // One ranked and three solo challenges a week, so every type comes once in a cycle.
    static var cycleLength: Int { rankedKinds.count }

    // Every challenge that can come up.
    static var poolSize: Int { WeeklyChallengeKind.allCases.reduce(0) { $0 + $1.variantCount } }

    // MARK: Picking the week

    // What a challenge asks for. Progress is worked out from it later.
    struct Rule: Hashable {
        let kind: WeeklyChallengeKind
        let target: Int
        let level: Int
        var category: CategoryToken?
        var secondCategory: CategoryToken?
        var miniGame: MiniGameKind?
        // For the accuracy challenges.
        var percent = 0
        // For timeOfDay: true before noon, false after 6 pm.
        var morning = false

        var rewardXP: Int { 100 + 50 * min(level, 2) }
    }

    static func rules(weekID: String) -> [Rule] {
        let index = weekIndex(weekID)
        let cycle = index.floorDiv(cycleLength)
        let slot = index - cycle * cycleLength
        let solo = cycleOrder(soloKinds, cycle: cycle, salt: "solo", perWeek: perWeek - 1)
        let ranked = cycleOrder(rankedKinds, cycle: cycle, salt: "ranked", perWeek: 1)
        let kinds = Array(solo[(slot * (perWeek - 1))..<((slot + 1) * (perWeek - 1))]) + [ranked[slot]]

        var generator = SeededGenerator(seed: "week-\(weekID)")
        // Two challenges of the same week never ask for the same category.
        var categories = shuffle(CategoryToken.allCases, using: &generator)
        func nextCategory() -> CategoryToken {
            categories.isEmpty ? .general : categories.removeFirst()
        }
        return kinds.map { kind in
            let level = Int(generator.next() % UInt64(kind.targets.count))
            var rule = Rule(kind: kind, target: kind.targets[level], level: level)
            switch kind {
            case .categoryGames, .categoryCorrect:
                rule.category = nextCategory()
            case .categoryAccuracy:
                rule.category = nextCategory()
                rule.percent = 70
            case .twoCategories:
                rule.category = nextCategory()
                rule.secondCategory = nextCategory()
            case .oneMiniGame:
                let games: [MiniGameKind] = [.memory, .language, .creativity]
                rule.miniGame = games[Int(generator.next() % 3)]
            case .accurateGames:
                // A higher score needs fewer games.
                rule.percent = [70, 80, 90][level]
            case .rankedAccuracy:
                rule.percent = 70
            case .timeOfDay:
                rule.morning = generator.next() % 2 == 0
            default:
                break
            }
            return rule
        }
    }

    // The order of the types in one cycle. Types at the end of the last cycle are moved
    // out of the first week of this one, so no type comes two weeks in a row.
    static func cycleOrder(_ kinds: [WeeklyChallengeKind], cycle: Int, salt: String,
                           perWeek: Int) -> [WeeklyChallengeKind] {
        var order = rawOrder(kinds, cycle: cycle, salt: salt)
        let previousLastWeek = Set(rawOrder(kinds, cycle: cycle - 1, salt: salt).suffix(perWeek))
        // Only the middle weeks are used for swapping, so the last week stays as rawOrder made it.
        let middle = Array(perWeek..<max(perWeek, order.count - perWeek))
        var free = middle.filter { !previousLastWeek.contains(order[$0]) }
        for position in 0..<perWeek where previousLastWeek.contains(order[position]) {
            guard let swap = free.popLast() else { break }
            order.swapAt(position, swap)
        }
        return order
    }

    private static func rawOrder(_ kinds: [WeeklyChallengeKind], cycle: Int, salt: String) -> [WeeklyChallengeKind] {
        var generator = SeededGenerator(seed: "\(salt)-cycle-\(cycle)")
        return shuffle(kinds, using: &generator)
    }

    // Our own shuffle, so the order can't change with a new Swift version.
    static func shuffle<T>(_ items: [T], using generator: inout SeededGenerator) -> [T] {
        var items = items
        guard items.count > 1 else { return items }
        for index in stride(from: items.count - 1, to: 0, by: -1) {
            let other = Int(generator.next() % UInt64(index + 1))
            items.swapAt(index, other)
        }
        return items
    }

    // Weeks since the week of 1 January 2024. "2026-W52" style ids.
    static func weekIndex(_ weekID: String) -> Int {
        let parts = weekID.split(separator: "-W")
        guard parts.count == 2, let year = Int(parts[0]), let week = Int(parts[1]) else { return 0 }
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        guard let monday = calendar.date(from: DateComponents(weekday: 2, weekOfYear: week, yearForWeekOfYear: year)),
              let start = calendar.date(from: DateComponents(weekday: 2, weekOfYear: 1, yearForWeekOfYear: 2024))
        else { return 0 }
        return Int((monday.timeIntervalSince(start) / (7 * 24 * 3600)).rounded())
    }

    // MARK: Progress

    static func challenges(weekID: String, history: [HistoryEntry],
                           calendar: Calendar = .current) -> [WeeklyChallenge] {
        let week = history.filter { $0.date.weekID == weekID && !$0.isReward }
        return rules(weekID: weekID).map { rule in
            WeeklyChallenge(id: "\(weekID).\(rule.kind.rawValue)", weekID: weekID, kind: rule.kind,
                            title: title(for: rule), target: rule.target,
                            progress: min(progress(for: rule, in: week, calendar: calendar), rule.target),
                            rewardXP: rule.rewardXP)
        }
    }

    // Idea Sprint has no right answers, so it isn't used for answers and accuracy.
    private static func answered(_ games: [HistoryEntry]) -> [HistoryEntry] {
        games.filter { $0.mode != .creativity && $0.total > 0 }
    }

    private static func correct(_ games: [HistoryEntry]) -> Int {
        answered(games).reduce(0) { $0 + $1.correct }
    }

    private static func ranked(_ games: [HistoryEntry]) -> [HistoryEntry] {
        games.filter { !$0.mode.isPractice }
    }

    private static func isMiniGame(_ entry: HistoryEntry) -> Bool {
        [.memory, .language, .creativity].contains(entry.mode)
    }

    private static func byDay(_ games: [HistoryEntry], _ calendar: Calendar) -> [Date: [HistoryEntry]] {
        Dictionary(grouping: games) { calendar.startOfDay(for: $0.date) }
    }

    static func progress(for rule: Rule, in week: [HistoryEntry], calendar: Calendar = .current) -> Int {
        let n = rule.target
        func inCategory(_ category: CategoryToken?) -> [HistoryEntry] {
            week.filter { $0.category == category }
        }
        func accurate(_ games: [HistoryEntry]) -> Int {
            answered(games).filter { $0.accuracy >= rule.percent }.count
        }

        switch rule.kind {
        case .playGames:
            return week.count
        case .correctAnswers:
            return correct(week)
        case .activeDays:
            return byDay(week, calendar).count
        case .dayStreak:
            return longestRun(Set(byDay(week, calendar).keys), calendar)
        case .everyCategory:
            let counts = Dictionary(grouping: week, by: \.category).mapValues(\.count)
            return CategoryToken.allCases.reduce(0) { $0 + min(counts[$1] ?? 0, n) }
        case .categoryGames:
            return inCategory(rule.category).count
        case .categoryCorrect:
            return correct(inCategory(rule.category))
        case .atlasGames:
            return week.filter { $0.mode == .bot }.count
        case .atlasCorrect:
            return correct(week.filter { $0.mode == .bot })
        case .miniGames:
            return week.filter { isMiniGame($0) }.count
        case .oneMiniGame:
            return week.filter { $0.mode == rule.miniGame?.historyMode }.count
        case .practiceQuizzes:
            return week.filter { $0.mode == .quiz }.count
        case .perfectGames:
            return answered(week).filter { $0.correct == $0.total }.count
        case .accurateGames:
            return accurate(week)
        case .categoryAccuracy:
            return accurate(inCategory(rule.category))
        case .personalBests:
            return week.filter(\.isPersonalBest).count
        case .earnXP:
            return week.reduce(0) { $0 + $1.xp }
        case .longGames:
            return answered(week).filter { $0.total >= 10 }.count
        case .bigScores:
            return answered(week).filter { $0.correct >= 8 }.count
        case .busyDays:
            return byDay(week, calendar).values.filter { $0.count >= 3 }.count
        case .weekend:
            return week.filter { calendar.isDateInWeekend($0.date) }.count
        case .timeOfDay:
            return week.filter {
                let hour = calendar.component(.hour, from: $0.date)
                return rule.morning ? hour < 12 : hour >= 18
            }.count
        case .bestDay:
            return byDay(week, calendar).values.map { correct($0) }.max() ?? 0
        case .twoCategories:
            // Half the target in each one, so both have to be played.
            let half = n / 2
            return min(inCategory(rule.category).count, half) + min(inCategory(rule.secondCategory).count, half)
        case .rankedGames:
            return ranked(week).count
        case .rankedWins:
            return week.filter(\.isWin).count
        case .podiums:
            return ranked(week).filter { entry in
                entry.placement.hasPrefix("Draw") || ["1st", "2nd", "3rd"].contains { entry.placement.hasPrefix($0) }
            }.count
        case .rankedCorrect:
            return correct(ranked(week))
        case .opponents:
            return Set(ranked(week).flatMap(\.playerIDs)).count
        case .rankedXP:
            return ranked(week).reduce(0) { $0 + $1.xp }
        case .rankedCategories:
            return Set(ranked(week).map(\.category)).count
        case .rankedAccuracy:
            return accurate(ranked(week))
        }
    }

    // The most days in a row that have a game.
    private static func longestRun(_ days: Set<Date>, _ calendar: Calendar) -> Int {
        var best = 0
        for day in days {
            // Only start counting at the first day of a run.
            guard let before = calendar.date(byAdding: .day, value: -1, to: day), !days.contains(before) else { continue }
            var length = 1
            var next = day
            while let following = calendar.date(byAdding: .day, value: 1, to: next), days.contains(following) {
                length += 1
                next = following
            }
            best = max(best, length)
        }
        return best
    }

    // MARK: Text

    static func title(for rule: Rule) -> String {
        let n = rule.target
        let category = rule.category?.name ?? ""
        switch rule.kind {
        case .playGames: return "Finish \(n) games"
        case .correctAnswers: return "Get \(n) correct answers"
        case .activeDays: return "Play on \(n) different days"
        case .dayStreak: return "Play \(n) days in a row"
        case .everyCategory:
            return n == 1 ? "Finish a game in all 5 categories" : "Finish \(n) games in every category"
        case .categoryGames: return "Finish \(n) \(category) games"
        case .categoryCorrect: return "Get \(n) correct answers in \(category)"
        case .atlasGames: return "Play \(n) matches against Atlas"
        case .atlasCorrect: return "Get \(n) correct answers against Atlas"
        case .miniGames: return "Finish \(n) mini-games"
        case .oneMiniGame: return "Finish \(n) games of \(rule.miniGame?.title ?? "a mini-game")"
        case .practiceQuizzes: return "Finish \(n) practice quizzes"
        case .perfectGames: return "Get every answer right in \(n) games"
        case .accurateGames: return "Score \(rule.percent)% or more in \(n) games"
        case .categoryAccuracy: return "Score \(rule.percent)% or more in \(n) \(category) games"
        case .personalBests: return "Set \(n) personal bests"
        case .earnXP: return "Earn \(n.formatted()) XP from games"
        case .longGames: return "Finish \(n) games with 10 or more questions"
        case .bigScores: return "Get 8 or more right in a game, \(n) times"
        case .busyDays: return "Finish 3 games in one day, on \(n) days"
        case .weekend: return "Finish \(n) games on Saturday or Sunday"
        case .timeOfDay: return rule.morning ? "Finish \(n) games before noon" : "Finish \(n) games after 6 pm"
        case .bestDay: return "Get \(n) correct answers in a single day"
        case .twoCategories:
            let second = rule.secondCategory?.name ?? ""
            return "Finish \(n / 2) games in both \(category) and \(second)"
        case .rankedGames: return "Play \(n) multiplayer or tournament matches"
        case .rankedWins: return "Win \(n) multiplayer or tournament matches"
        case .podiums: return "Finish in the top 3 in \(n) ranked matches"
        case .rankedCorrect: return "Get \(n) correct answers in ranked matches"
        case .opponents: return "Play against \(n) different players"
        case .rankedXP: return "Earn \(n) XP in ranked matches"
        case .rankedCategories: return "Play ranked matches in \(n) categories"
        case .rankedAccuracy: return "Score \(rule.percent)% or more in \(n) ranked matches"
        }
    }

    // e.g. "3 days left", counted to the end of Sunday.
    static func timeLeftText(now: Date = .now) -> String {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        guard let end = calendar.dateInterval(of: .weekOfYear, for: now)?.end else { return "" }
        let hours = Int(end.timeIntervalSince(now) / 3600)
        if hours < 24 { return hours <= 1 ? "Ends within the hour" : "\(hours) hours left" }
        let days = hours / 24
        return days == 1 ? "1 day left" : "\(days) days left"
    }
}

// MARK: - Seeded random numbers

// SplitMix64, seeded from a string with FNV-1a. String.hashValue changes every launch,
// so it can't be used for a pick that has to be the same on every phone.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: String) {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in seed.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        state = hash
    }

    mutating func next() -> UInt64 {
        state &+= 0x9e37_79b9_7f4a_7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
        z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
        return z ^ (z >> 31)
    }
}

private extension Int {
    // Rounds down for negative numbers too, so weeks before 2024 still get a cycle.
    func floorDiv(_ divisor: Int) -> Int {
        let result = self / divisor
        return (self % divisor != 0 && (self < 0) != (divisor < 0)) ? result - 1 : result
    }
}
