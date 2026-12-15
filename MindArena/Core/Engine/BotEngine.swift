//
//  BotEngine.swift
//  MindArena
//
//  Created by Mohamed Naeem on 15/12/2026.
//

import Foundation

// Atlas's brain. It keeps a skill rating for the player (like chess Elo), so it
// knows how likely the player is to get each question right, and it plays as a
// close rival around that level. It also learns the player's weak categories
// from their history. No views or Firebase here, so it can be unit tested.
struct BotEngine {
    // Player skill. 1000 is about a Medium question.
    private(set) var playerRating: Double
    private(set) var adaptive: AdaptiveDifficulty

    static let startRating: Double = 1000
    static let ratingRange: ClosedRange<Double> = 400...2000
    // How far one answer moves the rating.
    static let kFactor: Double = 32
    // Atlas never becomes perfect or useless.
    static let accuracyRange: ClosedRange<Double> = 0.35...0.95

    var level: Difficulty { adaptive.level }

    init(start: Difficulty, rating: Double = BotEngine.startRating) {
        adaptive = AdaptiveDifficulty(start: start)
        playerRating = min(max(rating, Self.ratingRange.lowerBound), Self.ratingRange.upperBound)
    }

    // MARK: Ratings

    // How hard each level is on the same scale as the player.
    static func rating(for level: Difficulty) -> Double {
        switch level {
        case .easy: 800
        case .medium: 1000
        case .hard: 1200
        }
    }

    // Chance the player answers a question of this level correctly (Elo formula).
    func playerChance(at level: Difficulty) -> Double {
        1 / (1 + pow(10, (Self.rating(for: level) - playerRating) / 400))
    }

    // MARK: Atlas's answer

    // What Atlas will do on one question.
    struct Plan: Equatable {
        let isCorrect: Bool
        let choice: Int
        let seconds: Double
    }

    // Halfway between the level's normal accuracy and the player's own chance,
    // so Atlas is harder for strong players and kinder to new ones.
    func atlasAccuracy() -> Double {
        let mixed = (BotProfile.accuracy(for: level) + playerChance(at: level)) / 2
        return min(max(mixed, Self.accuracyRange.lowerBound), Self.accuracyRange.upperBound)
    }

    func plan(for question: LiveQuestion, timerSeconds: Int,
              using generator: inout some RandomNumberGenerator) -> Plan {
        let isCorrect = Double.random(in: 0..<1, using: &generator) < atlasAccuracy()
        let choice = isCorrect ? question.correctIndex : Self.plausibleWrongAnswer(for: question, using: &generator)
        let seconds = Double.random(in: BotProfile.responseRange(for: level), using: &generator)
        // Always answers before the time runs out.
        return Plan(isCorrect: isCorrect, choice: choice, seconds: min(seconds, Double(max(timerSeconds - 1, 1))))
    }

    // When Atlas is wrong it picks something a person might pick: for number
    // answers the one closest to the right number, otherwise any wrong option.
    static func plausibleWrongAnswer(for question: LiveQuestion,
                                     using generator: inout some RandomNumberGenerator) -> Int {
        let wrong = question.options.indices.filter { $0 != question.correctIndex }
        if let right = Double(question.options[question.correctIndex]) {
            let distances = wrong.compactMap { index in
                Double(question.options[index]).map { (index: index, distance: abs($0 - right)) }
            }
            if distances.count == wrong.count, let closest = distances.min(by: { $0.distance < $1.distance }) {
                return closest.index
            }
        }
        return wrong.randomElement(using: &generator) ?? 0
    }

    // MARK: Learning from the player

    // Updates the rating and the level after the player's answer.
    // A quick right answer counts a bit more than a slow one. Returns true if the level changed.
    @discardableResult
    mutating func record(isCorrect: Bool, secondsTaken: Double) -> Bool {
        let expected = playerChance(at: level)
        let actual = isCorrect ? (secondsTaken < ScoringEngine.quickAnswerSeconds ? 1 : 0.85) : 0
        let updated = playerRating + Self.kFactor * (actual - expected)
        playerRating = min(max(updated, Self.ratingRange.lowerBound), Self.ratingRange.upperBound)
        return adaptive.record(isCorrect: isCorrect)
    }

    // Starting rating for a category, from how well the player did there before.
    // 60% accuracy is average; every 10% above or below moves it 50 points.
    static func startingRating(for category: CategoryToken, history: [HistoryEntry]) -> Double {
        let games = history.filter { $0.category == category && $0.total > 0 }
        let correct = games.reduce(0) { $0 + $1.correct }
        let total = games.reduce(0) { $0 + $1.total }
        guard total > 0 else { return startRating }
        let accuracy = Double(correct) / Double(total)
        let rating = startRating + (accuracy - 0.6) * 500
        return min(max(rating, ratingRange.lowerBound), ratingRange.upperBound)
    }

    // The quiz category with the lowest accuracy, so Atlas can suggest practising it.
    // Needs at least 5 answers in a category before it judges it.
    static func weakestCategory(in history: [HistoryEntry]) -> CategoryToken? {
        var answered: [CategoryToken: (correct: Int, total: Int)] = [:]
        for entry in history where entry.total > 0 {
            let sum = answered[entry.category] ?? (0, 0)
            answered[entry.category] = (sum.correct + entry.correct, sum.total + entry.total)
        }
        return answered
            .filter { $0.value.total >= 5 }
            .min { Double($0.value.correct) / Double($0.value.total) < Double($1.value.correct) / Double($1.value.total) }?
            .key
    }

    // MARK: Questions

    // The next question not asked yet, as close to the current level as possible.
    static func nextQuestion(from pool: [LiveQuestion], level: Difficulty, asked: Set<String>) -> LiveQuestion? {
        let unused = pool.filter { !asked.contains($0.id) }
        return unused.min { abs(rating(for: $0.difficulty) - rating(for: level)) < abs(rating(for: $1.difficulty) - rating(for: level)) }
    }
}
