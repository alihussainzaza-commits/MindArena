//
//  BadgeEvaluatorTests.swift
//  MindArenaTests
//
//  Created by Mohamed Naeem on 15/12/2026.
//

import Foundation
import Testing
@testable import MindArena

@MainActor
struct BadgeEvaluatorTests {
    private func win(_ category: CategoryToken = .reasoning) -> GameEvent {
        GameEvent(mode: .multiplayer, category: category, correct: 7, total: 10, placement: 1)
    }

    private func loss() -> GameEvent {
        GameEvent(mode: .multiplayer, category: .reasoning, correct: 3, total: 10, placement: 3)
    }

    // Runs a list of games one after another.
    private func play(_ events: [GameEvent]) -> BadgeState {
        events.reduce(BadgeState()) { BadgeEvaluator.apply($1, to: $0).state }
    }

    // MARK: Wins

    @Test func firstWinUnlocksOnce() {
        let first = BadgeEvaluator.apply(win(), to: BadgeState())
        #expect(first.unlocked.contains(BadgeUnlock(badge: .firstWin, tier: .bronze)))
        let second = BadgeEvaluator.apply(win(), to: first.state)
        #expect(!second.unlocked.contains { $0.badge == .firstWin })
    }

    @Test func practiceWinsDoNotCountAsWins() {
        let bot = GameEvent(mode: .bot, category: .reasoning, correct: 8, total: 10, placement: 1)
        let state = BadgeEvaluator.apply(bot, to: BadgeState()).state
        #expect(state.count(.firstWin) == 0)
        #expect(state.count(.curiousMind) == 1)
    }

    @Test func onARollKeepsTheBestStreak() {
        let state = play([win(), win(), win(), loss(), win()])
        #expect(state.winStreak == 1)
        #expect(state.count(.onARoll) == 3)
        #expect(BadgeEvaluator.tier(for: .onARoll, count: state.count(.onARoll)) == .bronze)
    }

    @Test func comebackNeedsAWinFromBehind() {
        var behind = loss()
        behind.wasBehindAtHalf = true
        #expect(BadgeEvaluator.apply(behind, to: BadgeState()).state.count(.comeback) == 0)
        var turned = win()
        turned.wasBehindAtHalf = true
        #expect(BadgeEvaluator.apply(turned, to: BadgeState()).state.count(.comeback) == 1)
    }

    // MARK: Other badges

    @Test func perfectRoundOnlyForQuizGames() {
        let perfect = GameEvent(mode: .bot, category: .reasoning, correct: 10, total: 10)
        #expect(BadgeEvaluator.apply(perfect, to: BadgeState()).state.count(.perfectRound) == 1)
        let memory = GameEvent(mode: .memory, category: .memory, correct: 6, total: 6, isPerfect: true)
        let state = BadgeEvaluator.apply(memory, to: BadgeState()).state
        #expect(state.count(.perfectRound) == 0)
        #expect(state.count(.memoryMaster) == 1)
    }

    @Test func logicExpertNeedsHardReasoning() {
        var event = GameEvent(mode: .bot, category: .reasoning, correct: 6, total: 10)
        event.finalDifficulty = .medium
        #expect(BadgeEvaluator.apply(event, to: BadgeState()).state.count(.logicExpert) == 0)
        event.finalDifficulty = .hard
        #expect(BadgeEvaluator.apply(event, to: BadgeState()).state.count(.logicExpert) == 1)
    }

    @Test func quickAnswersAddUp() {
        var event = win()
        event.quickCorrect = 3
        let state = play([event, event])
        #expect(state.count(.quickThinker) == 6)
    }

    @Test func explorerCountsDifferentCategories() {
        let state = play([win(.reasoning), win(.reasoning), win(.language), win(.memory)])
        #expect(state.count(.explorer) == 3)
        let all = play([.reasoning, .memory, .creativity, .language, .general].map { win($0) })
        #expect(all.count(.explorer) == 5)
    }

    @Test func championGetsCampusChampion() {
        var event = GameEvent(mode: .tournament, category: .reasoning, correct: 9, total: 10, placement: 1)
        event.isChampion = true
        let result = BadgeEvaluator.apply(event, to: BadgeState())
        #expect(result.unlocked.contains(BadgeUnlock(badge: .campusChampion, tier: .bronze)))
    }

    @Test func championRewardKeepsTheStreak() {
        var reward = GameEvent(mode: .tournament, category: .reasoning, correct: 0, total: 0)
        reward.isChampion = true
        let state = play([win(), win(), reward])
        #expect(state.winStreak == 2)
        #expect(state.count(.firstWin) == 2)
        #expect(state.count(.campusChampion) == 1)
    }

    // MARK: Tiers

    @Test func tiersNeedThreeAndFiveTimesTheTarget() {
        #expect(BadgeEvaluator.tier(for: .tenWins, count: 9) == nil)
        #expect(BadgeEvaluator.tier(for: .tenWins, count: 10) == .bronze)
        #expect(BadgeEvaluator.tier(for: .tenWins, count: 30) == .silver)
        #expect(BadgeEvaluator.tier(for: .tenWins, count: 55) == .gold)
    }

    @Test(arguments: BadgeID.allCases)
    func everyBadgeHasThreeColours(badge: BadgeID) {
        let goal = BadgeEvaluator.target(for: badge)
        #expect(BadgeEvaluator.tier(for: badge, count: goal - 1) == nil)
        #expect(BadgeEvaluator.tier(for: badge, count: goal) == .bronze)
        #expect(BadgeEvaluator.tier(for: badge, count: goal * 3) == .silver)
        #expect(BadgeEvaluator.tier(for: badge, count: goal * 5) == .gold)
        #expect(BadgeEvaluator.nextTierTarget(for: badge, count: goal * 5) == nil)
    }

    @Test func explorerTiersNeedEveryCategory() {
        let round = CategoryToken.allCases.map { win($0) }
        func tier(_ rounds: Int, extra: [GameEvent] = []) -> BadgeTier? {
            let games = Array(repeating: round, count: rounds).flatMap { $0 } + extra
            return BadgeEvaluator.tier(for: .explorer, count: play(games).count(.explorer))
        }
        #expect(tier(1) == .bronze)
        #expect(tier(3) == .silver)
        #expect(tier(5) == .gold)
        // Many games in one category don't help.
        #expect(tier(1, extra: Array(repeating: win(.memory), count: 40)) == .bronze)
    }

    @Test func oldCategoryListStillCounts() {
        #expect(GameRecorder.categoryGames(["categories": ["memory", "language"]]) == [.memory: 1, .language: 1])
        #expect(GameRecorder.categoryGames(["categoryGames": ["memory": 4]]) == [.memory: 4])
    }

    @Test func reachingSilverIsReportedAsNew() {
        let start = BadgeState(counts: [.firstWin: 2])
        let result = BadgeEvaluator.apply(win(), to: start)
        #expect(result.unlocked.contains(BadgeUnlock(badge: .firstWin, tier: .silver)))
    }

    // MARK: Weekly challenge and prestige

    private func entry(_ category: CategoryToken, correct: Int, date: Date = .now) -> HistoryEntry {
        HistoryEntry(id: UUID().uuidString, title: "Game", mode: .bot, category: category,
                     placement: "Practice", points: 0, correct: correct, total: 10, xp: 0, date: date)
    }

    @Test func weeklyChallengeIsTheSameForTheWholeWeek() {
        let week = Date.now.weekID
        let a = BadgeEvaluator.weeklyChallenge(weekID: week, history: [])
        let b = BadgeEvaluator.weeklyChallenge(weekID: week, history: [])
        #expect(a.title == b.title)
        #expect(a.progress == 0)
    }

    @Test func weeklyChallengeOnlyCountsThisWeek() {
        let week = Date.now.weekID
        let old = Date.now.addingTimeInterval(-14 * 24 * 3600)
        let history = (0..<5).map { _ in entry(.reasoning, correct: 10) }
            + [entry(.language, correct: 10, date: old)]
        let challenge = BadgeEvaluator.weeklyChallenge(weekID: week, history: history)
        #expect(challenge.progress <= challenge.target)
        // Five games and 50 correct this week, but only one category.
        #expect(challenge.isComplete == !challenge.title.contains("categories"))
    }

    // Friends could give each other wins, so nothing changes, also not the streak.
    @Test func friendMatchesChangeNothing() {
        var state = BadgeState()
        state.winStreak = 2
        var event = GameEvent(mode: .friendly, category: .memory, correct: 10, total: 10)
        event.placement = 1
        event.quickCorrect = 10
        event.wasBehindAtHalf = true
        let (after, unlocked) = BadgeEvaluator.apply(event, to: state)
        #expect(after == state && unlocked.isEmpty)
        event.placement = 2
        #expect(BadgeEvaluator.apply(event, to: state).state == state)
    }

    @Test func friendMatchesDoNotCountForTheWeek() {
        let week = Date.now.weekID
        let games = CategoryToken.allCases.map { category in
            var game = entry(category, correct: 10)
            game.mode = .friendly
            game.placement = "1st of 2"
            return game
        }
        #expect(BadgeEvaluator.weeklyChallenge(weekID: week, history: games).progress == 0)
        let summary = WeekSummary(history: games)
        #expect(summary.rankedMatches == 0 && summary.wins == 0 && summary.practiceGames == 0)
    }

    @Test func prestigeStartsAfterTheTopLevel() {
        let top = LevelSystem.thresholds.last ?? 0
        #expect(BadgeEvaluator.prestige(totalXP: top) == 0)
        #expect(BadgeEvaluator.prestige(totalXP: top + 4999) == 0)
        #expect(BadgeEvaluator.prestige(totalXP: top + 5000) == 1)
        #expect(BadgeEvaluator.prestige(totalXP: top + 12000) == 2)
    }
}
