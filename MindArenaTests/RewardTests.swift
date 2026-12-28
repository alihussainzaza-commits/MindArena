//
//  RewardTests.swift
//  MindArenaTests
//
//  Created by Mohamed Naeem on 26/12/2026.
//

import Foundation
import Testing
@testable import MindArena

// Remembers what it was asked to save.
@MainActor
private final class SpyProgressService: ProgressServiceProtocol {
    var savedIDs: [String] = []
    var saveWorks = true
    var loadWorks = true
    var entries: [HistoryEntry] = []
    var championXP = 0

    func badges() async throws -> [BadgeProgress] { [] }

    func history() async throws -> [HistoryEntry] {
        if !loadWorks { throw URLError(.notConnectedToInternet) }
        return entries
    }

    func saveBotMatch(_ result: BotMatchResult, category: CategoryToken) async throws -> [BadgeUnlock] {
        savedIDs.append(result.id)
        await Task.yield()
        if !saveWorks { throw URLError(.notConnectedToInternet) }
        return [BadgeUnlock(badge: .curiousMind, tier: .bronze), BadgeUnlock(badge: .quickThinker, tier: .gold)]
    }

    func saveRoomMatch(_ result: MatchResult, room: GameRoom) async -> [BadgeUnlock]? { nil }

    func claimChampionRewards() async -> Int {
        defer { championXP = 0 }
        return championXP
    }

    func totalXP() async -> Int? { nil }
}

// Counts the saves of a mini-game.
@MainActor
private final class SpyMiniGameService: MiniGameServiceProtocol {
    var saves = 0

    func save(_ result: MiniGameResult) async {
        saves += 1
        await Task.yield()
    }
}

@MainActor
struct RewardTests {
    private func entry(_ mode: HistoryMode, _ placement: String, correct: Int = 5, total: Int = 10,
                       xp: Int = 50, date: Date = .now) -> HistoryEntry {
        HistoryEntry(id: UUID().uuidString, title: "Game", mode: mode, category: .reasoning, placement: placement,
                     points: 0, correct: correct, total: total, xp: xp, date: date)
    }

    // MARK: XP

    @Test func rankedXPCountsForTheWeekAndTheCategory() {
        let saved: [String: Any] = ["totalXP": 100, "weeklyXP": 40, "weekId": "2026-W52", "categoryXP": ["reasoning": 30]]
        let fields = GameRecorder.xpFields(saved: saved, adding: 50, category: .reasoning,
                                           countsForWeek: true, week: "2026-W52")
        #expect(fields["totalXP"] as? Int == 150)
        #expect(fields["weeklyXP"] as? Int == 90)
        #expect(fields["categoryXP.reasoning"] as? Int == 80)
    }

    @Test func practiceXPOnlyChangesTheTotal() {
        let fields = GameRecorder.xpFields(saved: ["totalXP": 100, "weeklyXP": 40], adding: 50, category: .memory,
                                           countsForWeek: false, week: "2026-W52")
        #expect(fields["totalXP"] as? Int == 150)
        #expect(Set(fields.keys) == ["totalXP", "level"])
    }

    // MARK: Practice and ranked

    @Test func practiceNeverCountsAsAWin() {
        #expect(!entry(.bot, "1st of 2").isWin)
        #expect(!entry(.memory, "Practice").isWin)
        #expect(entry(.multiplayer, "1st of 4").isWin)
        #expect(!entry(.multiplayer, "2nd of 4").isWin)
    }

    @Test func weekKeepsRankedAndPracticeApart() {
        let old = Date.now.addingTimeInterval(-8 * 24 * 3600)
        let week = WeekSummary(history: [
            entry(.multiplayer, "1st of 4", correct: 8),
            entry(.tournament, "2nd of 2", correct: 6),
            entry(.bot, "Practice", correct: 1, xp: 25),
            entry(.language, "Practice", correct: 3, xp: 40),
            entry(.multiplayer, "1st of 4", date: old)
        ])
        #expect(week.rankedMatches == 2)
        #expect(week.winRate == 50)
        #expect(week.rankedAccuracy == 70)
        #expect(week.practiceGames == 2)
        #expect(week.practiceAccuracy == 20)
        #expect(week.practiceXP == 65)
    }

    @Test func championPrizeIsNotAMatch() {
        let prize = entry(.tournament, "1st · Champion", correct: 0, total: 0, xp: 500)
        #expect(prize.isReward)
        #expect(!prize.isWin)
        #expect(WeekSummary(history: [prize]).rankedMatches == 0)
    }

    // MARK: Bot match

    // Plays every question, picking the right answer.
    private func finishedMatch(_ service: SpyProgressService) async -> BotMatchViewModel {
        let model = BotMatchViewModel(setup: BotSetup(), service: service) { _ in
            Array(SeedData.liveQuestions.prefix(3))
        }
        await model.prepare()
        while let question = model.question {
            model.select(question.correctIndex)
            model.submit()
            if model.isLastQuestion { break }
            await model.nextQuestion()
        }
        return model
    }

    @Test func tappingTheLastBotButtonAgainSavesOnce() async {
        let service = SpyProgressService()
        let model = await finishedMatch(service)
        async let first: Void = model.nextQuestion()
        async let second: Void = model.nextQuestion()
        _ = await (first, second)
        await model.nextQuestion()
        #expect(service.savedIDs.count == 1)
        #expect(model.saveState == .saved)
        #expect(model.result?.quickCorrect == 3)
    }

    @Test func savingAgainKeepsTheSameMatch() async {
        let service = SpyProgressService()
        service.saveWorks = false
        let model = await finishedMatch(service)
        await model.nextQuestion()
        #expect(model.saveState == .failed)
        service.saveWorks = true
        await model.save()
        await model.save()
        #expect(model.saveState == .saved)
        #expect(service.savedIDs.count == 2)
        #expect(Set(service.savedIDs).count == 1)
    }

    @Test func botReviewShowsThePlayersAnswers() async {
        let model = await finishedMatch(SpyProgressService())
        #expect(model.review.count == 3)
        #expect(model.review.filter(\.isCorrect).count == 3)
        #expect(model.review.map(\.id) == model.questions.map(\.id))
    }

    @Test func botWithoutQuestionsCanTryAgain() async {
        var questions: [LiveQuestion] = []
        let model = BotMatchViewModel(setup: BotSetup(), service: SpyProgressService()) { _ in questions }
        await model.prepare()
        #expect(model.question == nil)
        #expect(!model.isLoading)
        questions = SeedData.liveQuestions
        await model.prepare()
        #expect(model.question != nil)
    }

    @Test func sameQuestionFromTwoQuizzesIsAskedOnce() {
        var copy = SeedData.liveQuestions[0]
        copy = LiveQuestion(id: "other", text: copy.text.uppercased(), options: copy.options,
                            correctIndex: copy.correctIndex, explanation: "")
        let questions = QuestionPool.unique(Array(SeedData.liveQuestions.prefix(2)) + [copy])
        #expect(questions.map(\.id) == ["ms1", "ms2"])
    }

    @Test func resultsShowTheBestNewBadge() async {
        let model = await finishedMatch(SpyProgressService())
        await model.nextQuestion()
        #expect(model.newBadge == BadgeUnlock(badge: .quickThinker, tier: .gold))
    }

    @Test func sameScoreIsATie() {
        func result(_ player: Int, _ atlas: Int) -> BotMatchResult {
            BotMatchResult(playerScore: player, atlasScore: atlas, correct: 0, total: 10, xpEarned: 20, finalDifficulty: .easy)
        }
        #expect(result(0, 0).isDraw && !result(0, 0).playerWon)
        #expect(result(200, 100).playerWon)
        #expect(!result(100, 200).playerWon && !result(100, 200).isDraw)
    }

    @Test func personalBestNeedsAnEarlierGame() {
        #expect(!GameRecorder.isBest(900, earlier: []))
        #expect(GameRecorder.isBest(900, earlier: [300, 800]))
        #expect(!GameRecorder.isBest(800, earlier: [300, 800]))
    }

    // MARK: Mini-games

    @Test func creativityGameSavesOnce() async {
        let service = SpyMiniGameService()
        let model = CreativityGameViewModel(difficulty: .easy, service: service)
        model.ideas = ["A flying school bus", "A garden on the roof", "A robot that cooks"]
        await model.submit()
        await model.submit()
        #expect(service.saves == 1)
    }

    // MARK: Progress screen

    @Test func failedLoadCanBeTriedAgain() async {
        let service = SpyProgressService()
        service.loadWorks = false
        let model = ProgressViewModel(service: service)
        await model.load()
        #expect(model.state == .failed)
        service.loadWorks = true
        service.entries = [entry(.bot, "Practice"), entry(.multiplayer, "1st of 2")]
        await model.load()
        #expect(model.state == .ready)
        #expect(model.ranked.count == 1)
        #expect(model.practice.count == 1)
    }

    @Test func championXPIsOnlyReturnedOnce() async {
        let service = SpyProgressService()
        service.championXP = 500
        let model = ProgressViewModel(service: service)
        #expect(await model.load() == 500)
        #expect(await model.load() == 0)
    }
}
