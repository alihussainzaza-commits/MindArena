//
//  QuestionPool.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 28/12/2026.
//

import Foundation

// Picks random questions without repeating the ones a player just had.
// No views or Firebase here, so it can be unit tested.
enum QuestionPool {
    // seen: question ids from oldest to newest.
    // New questions come first. When there aren't enough, the oldest seen ones come back.
    static func draw(_ count: Int, from pool: [LiveQuestion], seen: [String],
                     using generator: inout some RandomNumberGenerator) -> [LiveQuestion] {
        guard count > 0 else { return [] }
        let lastSeen = Dictionary(seen.enumerated().map { ($1, $0) }) { max($0, $1) }
        let questions = unique(pool)
        let new = mixLevels(questions.filter { lastSeen[$0.id] == nil }, using: &generator)
        let old = questions.filter { lastSeen[$0.id] != nil }
            .sorted { (lastSeen[$0.id] ?? 0) < (lastSeen[$1.id] ?? 0) }
        let picked = Array((new + old).prefix(count))
        return picked.shuffled(using: &generator).map { mixAnswers($0, using: &generator) }
    }

    // Takes from each level in turn, so a game isn't all easy or all hard.
    private static func mixLevels(_ questions: [LiveQuestion], using generator: inout some RandomNumberGenerator) -> [LiveQuestion] {
        var levels = Difficulty.allCases.map { level in
            questions.filter { $0.difficulty == level }.shuffled(using: &generator)
        }
        var mixed: [LiveQuestion] = []
        while levels.contains(where: { !$0.isEmpty }) {
            for index in levels.indices where !levels[index].isEmpty {
                mixed.append(levels[index].removeFirst())
            }
        }
        return mixed
    }

    // The bank always has the right answer first, so the answers have to be moved around.
    static func mixAnswers(_ question: LiveQuestion, using generator: inout some RandomNumberGenerator) -> LiveQuestion {
        guard question.options.indices.contains(question.correctIndex) else { return question }
        let order = question.options.indices.shuffled(using: &generator)
        var mixed = question
        mixed.options = order.map { question.options[$0] }
        mixed.correctIndex = order.firstIndex(of: question.correctIndex) ?? 0
        return mixed
    }

    // Two quizzes can have the same question with different ids.
    static func unique(_ questions: [LiveQuestion]) -> [LiveQuestion] {
        var texts: Set<String> = []
        return questions.filter { texts.insert($0.text.lowercased().trimmed).inserted }
    }
}

// Remembers which questions this player had, on this phone.
struct QuestionHistory {
    private let key: String
    private let defaults: UserDefaults
    // More than the biggest category, so it never fills up with one game.
    static let limit = 2000

    init(uid: String?, defaults: UserDefaults = .standard) {
        key = "seenQuestions.\(uid ?? "guest")"
        self.defaults = defaults
    }

    var seen: [String] { defaults.stringArray(forKey: key) ?? [] }

    func add(_ ids: [String]) {
        let new = Set(ids)
        let updated = seen.filter { !new.contains($0) } + ids
        defaults.set(Array(updated.suffix(Self.limit)), forKey: key)
    }
}

extension QuizSummary {
    private static let poolPrefix = "pool-"
    static let poolCounts = [5, 10, 15, 20]

    // Random questions from a category, used like a quiz so every mode can play it.
    static func randomMix(_ category: CategoryToken, count: Int = 10, seconds: Int = 20) -> QuizSummary {
        QuizSummary(id: poolPrefix + category.rawValue, title: "\(category.name) mix", category: category,
                    difficulty: .medium, questionCount: count, timePerQuestion: seconds, creatorName: "MindArena", plays: 0)
    }

    // Unlocked at levels 4 and 8.
    static func marathon(_ category: CategoryToken) -> QuizSummary { .randomMix(category, count: 20) }
    static func speedRound(_ category: CategoryToken) -> QuizSummary { .randomMix(category, seconds: 10) }

    var isRandomMix: Bool { Self.isRandomMix(id) }
    static func isRandomMix(_ id: String) -> Bool { id.hasPrefix(poolPrefix) }
}

extension CategoryToken {
    var name: String { SeedData.categories.first { $0.token == self }?.name ?? rawValue.capitalized }
}
