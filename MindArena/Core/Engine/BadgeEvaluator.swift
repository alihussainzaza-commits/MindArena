//
//  BadgeEvaluator.swift
//  MindArena
//
//  Created by Mohamed Naeem on 15/12/2026.
//

import Foundation

// Bronze, silver and gold. Bronze is the normal badge, the others need
// 3x and 5x the target, so there is still something to aim for after all 12.
enum BadgeTier: Int, CaseIterable, Comparable {
    case bronze = 1, silver = 3, gold = 5

    var title: String {
        switch self {
        case .bronze: "Bronze"
        case .silver: "Silver"
        case .gold: "Gold"
        }
    }

    static func < (lhs: BadgeTier, rhs: BadgeTier) -> Bool { lhs.rawValue < rhs.rawValue }
}

// One finished game, as the badge rules see it. Every mode sends one of these.
struct GameEvent: Hashable {
    var mode: HistoryMode
    var category: CategoryToken
    var correct: Int
    var total: Int
    // 1 = won. nil for practice games, which have no placement.
    var placement: Int?
    // Correct answers given in under 10 seconds.
    var quickCorrect = 0
    // The level a bot match ended on.
    var finalDifficulty: Difficulty?
    // Mini-games say this themselves (e.g. no mismatch in memory).
    var isPerfect = false
    // Behind at the halfway point, for the Comeback badge.
    var wasBehindAtHalf = false
    var isChampion = false

    var isWin: Bool { placement == 1 }
}

// What we remember between games so the badges can be worked out.
struct BadgeState: Hashable {
    var counts: [BadgeID: Int] = [:]
    // Wins in a row in multiplayer or tournaments.
    var winStreak = 0
    // Finished games in each category, for Explorer.
    var categoryGames: [CategoryToken: Int] = [:]

    func count(_ badge: BadgeID) -> Int { counts[badge] ?? 0 }
}

// A badge (or a higher tier of it) unlocked by a game.
struct BadgeUnlock: Hashable {
    let badge: BadgeID
    let tier: BadgeTier
}

extension [BadgeUnlock] {
    // The results only have space for one, so gold goes first.
    var best: BadgeUnlock? { self.max { $0.tier < $1.tier } }
}

// The badge rules in one place. Pure, so it can be unit tested.
enum BadgeEvaluator {
    // How many of each badge you need for bronze.
    static let targets: [BadgeID: Int] = [
        .firstWin: 1, .quickThinker: 5, .curiousMind: 5, .tenWins: 10,
        .perfectRound: 1, .onARoll: 3, .memoryMaster: 1, .wordWizard: 5,
        .logicExpert: 10, .explorer: 5, .comeback: 1, .campusChampion: 1
    ]

    static func target(for badge: BadgeID) -> Int { targets[badge] ?? 1 }

    // The highest tier reached with this count, or nil if not earned yet.
    static func tier(for badge: BadgeID, count: Int) -> BadgeTier? {
        BadgeTier.allCases.last { count >= target(for: badge) * $0.rawValue }
    }

    // Explorer goes in rounds: a round is one game in every category. Bronze needs 1 round,
    // silver 3 and gold 5, so playing only one category doesn't help.
    static func explorerCount(_ games: [CategoryToken: Int]) -> Int {
        let played = CategoryToken.allCases.map { games[$0] ?? 0 }
        let rounds = played.min() ?? 0
        return rounds * played.count + played.filter { $0 > rounds }.count
    }

    // Applies one finished game and returns the new state and anything unlocked.
    static func apply(_ event: GameEvent, to state: BadgeState) -> (state: BadgeState, unlocked: [BadgeUnlock]) {
        // Friend matches are only for fun.
        guard event.mode != .friendly else { return (state, []) }
        var next = state
        func add(_ badge: BadgeID, _ amount: Int = 1) {
            guard amount > 0 else { return }
            next.counts[badge, default: 0] += amount
        }

        let isQuiz = event.mode == .multiplayer || event.mode == .tournament || event.mode == .bot
            || event.mode == .quiz
        let isRanked = event.mode == .multiplayer || event.mode == .tournament

        // Wins only count in multiplayer and tournaments. The champion reward has
        // no placement, so it doesn't touch the streak.
        if isRanked && event.placement != nil {
            if event.isWin {
                add(.firstWin)
                add(.tenWins)
                next.winStreak += 1
                // On a Roll keeps the best streak, not the current one.
                next.counts[.onARoll] = max(next.count(.onARoll), next.winStreak)
                if event.wasBehindAtHalf { add(.comeback) }
            } else {
                next.winStreak = 0
            }
        }
        if event.isChampion { add(.campusChampion) }

        add(.quickThinker, event.quickCorrect)
        if event.mode.isPractice { add(.curiousMind) }
        if isQuiz && event.total > 0 && event.correct == event.total { add(.perfectRound) }
        if event.mode == .memory && event.isPerfect { add(.memoryMaster) }
        if event.mode == .language && event.isPerfect { add(.wordWizard) }
        if event.category == .reasoning && event.finalDifficulty == .hard { add(.logicExpert) }

        if event.total > 0 { next.categoryGames[event.category, default: 0] += 1 }
        next.counts[.explorer] = max(state.count(.explorer), explorerCount(next.categoryGames))

        // Anything that moved up a tier is new.
        let unlocked = BadgeID.allCases.compactMap { badge -> BadgeUnlock? in
            guard let after = tier(for: badge, count: next.count(badge)) else { return nil }
            let before = tier(for: badge, count: state.count(badge))
            return before == after ? nil : BadgeUnlock(badge: badge, tier: after)
        }
        return (next, unlocked)
    }

    // MARK: Weekly challenge

    // A new challenge each week, picked from the week number, so every player gets the same one.
    struct WeeklyChallenge: Hashable {
        let weekID: String
        let title: String
        let target: Int
        let progress: Int
        static let rewardXP = 100

        var isComplete: Bool { progress >= target }
    }

    static func weeklyChallenge(weekID: String, history: [HistoryEntry]) -> WeeklyChallenge {
        // The challenge gives XP, so friend matches don't count for it.
        let week = history.filter { $0.date.weekID == weekID && !$0.isReward && $0.mode != .friendly }
        let number = Int(weekID.split(separator: "W").last ?? "") ?? 0
        let progress: Int
        let title: String
        let target: Int
        switch number % 3 {
        case 0:
            title = "Play 5 games this week"
            target = 5
            progress = week.count
        case 1:
            title = "Get 30 correct answers this week"
            target = 30
            progress = week.reduce(0) { $0 + $1.correct }
        default:
            title = "Play 3 different categories this week"
            target = 3
            progress = Set(week.map(\.category)).count
        }
        return WeeklyChallenge(weekID: weekID, title: title, target: target, progress: min(progress, target))
    }

    // The count needed for the next tier, or nil once the top tier is reached.
    static func nextTierTarget(for badge: BadgeID, count: Int) -> Int? {
        BadgeTier.allCases.map { target(for: badge) * $0.rawValue }.first { count < $0 }
    }

    // MARK: Prestige

    // XP for one prestige star after the top level.
    static let xpPerPrestige = 5000

    // Stars earned past the last level, so XP still means something at the top.
    static func prestige(totalXP: Int) -> Int {
        guard let top = LevelSystem.thresholds.last, totalXP > top else { return 0 }
        return (totalXP - top) / xpPerPrestige
    }
}
