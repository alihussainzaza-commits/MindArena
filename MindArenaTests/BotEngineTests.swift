//
//  BotEngineTests.swift
//  MindArenaTests
//
//  Created by Mohamed Naeem on 15/12/2026.
//

import Foundation
import Testing
@testable import MindArena

// Same numbers every run, so the random parts of Atlas can be tested.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        // SplitMix64
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

@MainActor
struct BotEngineTests {
    private let sequence = LiveQuestion(id: "q1", text: "2, 4, 8, 16, ?", options: ["24", "30", "32", "64"],
                                        correctIndex: 2, explanation: "Doubles")
    private let words = LiveQuestion(id: "q2", text: "Which is a fruit?", options: ["Car", "Apple", "Chair", "Road"],
                                     correctIndex: 1, explanation: "")

    // MARK: Rating

    @Test func averagePlayerHasHalfChanceOnMedium() {
        let engine = BotEngine(start: .medium)
        #expect(abs(engine.playerChance(at: .medium) - 0.5) < 0.001)
        #expect(engine.playerChance(at: .easy) > engine.playerChance(at: .hard))
    }

    @Test func correctAnswersRaiseRatingAndMissesLowerIt() {
        var up = BotEngine(start: .medium)
        up.record(isCorrect: true, secondsTaken: 5)
        #expect(up.playerRating > BotEngine.startRating)

        var down = BotEngine(start: .medium)
        down.record(isCorrect: false, secondsTaken: 20)
        #expect(down.playerRating < BotEngine.startRating)
    }

    @Test func quickAnswersCountMoreThanSlowOnes() {
        var quick = BotEngine(start: .medium)
        var slow = BotEngine(start: .medium)
        quick.record(isCorrect: true, secondsTaken: 4)
        slow.record(isCorrect: true, secondsTaken: 15)
        #expect(quick.playerRating > slow.playerRating)
    }

    @Test func ratingStaysInsideItsRange() {
        var engine = BotEngine(start: .easy, rating: 5000)
        #expect(engine.playerRating == BotEngine.ratingRange.upperBound)
        for _ in 0..<200 { engine.record(isCorrect: false, secondsTaken: 20) }
        #expect(engine.playerRating >= BotEngine.ratingRange.lowerBound)
    }

    // MARK: Adaptive level

    @Test func threeCorrectRaiseTheLevelAndTwoMissesLowerIt() {
        var engine = BotEngine(start: .medium)
        for _ in 0..<3 { engine.record(isCorrect: true, secondsTaken: 5) }
        #expect(engine.level == .hard)
        engine.record(isCorrect: false, secondsTaken: 20)
        engine.record(isCorrect: false, secondsTaken: 20)
        #expect(engine.level == .medium)
    }

    // MARK: Atlas

    @Test func atlasIsTougherAgainstStrongPlayers() {
        let newPlayer = BotEngine(start: .medium, rating: 600)
        let strongPlayer = BotEngine(start: .medium, rating: 1600)
        #expect(strongPlayer.atlasAccuracy() > newPlayer.atlasAccuracy())
        #expect(BotEngine.accuracyRange.contains(newPlayer.atlasAccuracy()))
        #expect(BotEngine.accuracyRange.contains(strongPlayer.atlasAccuracy()))
    }

    @Test func atlasAnswersInsideTheLevelTimeAndBeforeTheTimer() {
        var generator = SeededGenerator(seed: 7)
        let engine = BotEngine(start: .hard)
        for _ in 0..<50 {
            let plan = engine.plan(for: sequence, timerSeconds: 20, using: &generator)
            #expect(BotProfile.responseRange(for: .hard).contains(plan.seconds))
            #expect(plan.isCorrect == (plan.choice == sequence.correctIndex))
        }
        let short = engine.plan(for: sequence, timerSeconds: 4, using: &generator)
        #expect(short.seconds <= 3)
    }

    @Test func atlasAccuracyMatchesTheEngineOverManyQuestions() {
        var generator = SeededGenerator(seed: 42)
        let engine = BotEngine(start: .medium)
        let rounds = 2000
        let correct = (0..<rounds).filter { _ in
            engine.plan(for: words, timerSeconds: 20, using: &generator).isCorrect
        }.count
        #expect(abs(Double(correct) / Double(rounds) - engine.atlasAccuracy()) < 0.05)
    }

    @Test func wrongNumberAnswerIsTheClosestNumber() {
        var generator = SeededGenerator(seed: 1)
        // Right answer is 32, so the believable mistake is 30.
        #expect(BotEngine.plausibleWrongAnswer(for: sequence, using: &generator) == 1)
    }

    @Test func wrongWordAnswerIsNeverTheRightOne() {
        var generator = SeededGenerator(seed: 3)
        for _ in 0..<30 {
            #expect(BotEngine.plausibleWrongAnswer(for: words, using: &generator) != words.correctIndex)
        }
    }

    // MARK: Learning from history

    private func entry(_ category: CategoryToken, correct: Int, total: Int) -> HistoryEntry {
        HistoryEntry(id: UUID().uuidString, title: "Game", mode: .bot, category: category,
                     placement: "Practice", points: 0, correct: correct, total: total, xp: 0, date: .now)
    }

    @Test func startingRatingFollowsPastAccuracy() {
        let good = [entry(.reasoning, correct: 9, total: 10)]
        let weak = [entry(.reasoning, correct: 3, total: 10)]
        #expect(BotEngine.startingRating(for: .reasoning, history: good) > BotEngine.startRating)
        #expect(BotEngine.startingRating(for: .reasoning, history: weak) < BotEngine.startRating)
        #expect(BotEngine.startingRating(for: .memory, history: good) == BotEngine.startRating)
    }

    @Test func findsTheWeakestCategory() {
        let history = [entry(.reasoning, correct: 9, total: 10),
                       entry(.language, correct: 4, total: 10),
                       entry(.memory, correct: 0, total: 2)]   // too few answers to judge
        #expect(BotEngine.weakestCategory(in: history) == .language)
        #expect(BotEngine.weakestCategory(in: []) == nil)
    }

    // MARK: Questions

    @Test func picksAnUnaskedQuestionClosestToTheLevel() {
        let easy = LiveQuestion(id: "e", text: "", options: ["a", "b", "c", "d"], correctIndex: 0,
                                explanation: "", difficulty: .easy)
        let hard = LiveQuestion(id: "h", text: "", options: ["a", "b", "c", "d"], correctIndex: 0,
                                explanation: "", difficulty: .hard)
        let medium = LiveQuestion(id: "m", text: "", options: ["a", "b", "c", "d"], correctIndex: 0,
                                  explanation: "", difficulty: .medium)
        let pool = [easy, medium, hard]
        #expect(BotEngine.nextQuestion(from: pool, level: .hard, asked: [])?.id == "h")
        #expect(BotEngine.nextQuestion(from: pool, level: .hard, asked: ["h"])?.id == "m")
        #expect(BotEngine.nextQuestion(from: pool, level: .easy, asked: ["e", "m", "h"]) == nil)
    }
}
