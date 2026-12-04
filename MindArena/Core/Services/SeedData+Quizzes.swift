//
//  SeedData+Quizzes.swift
//  MindArena
//
//  Created by Hamza Rasheed on 04/12/2026.
//

import Foundation

extension SeedData {
    private static func question(_ id: String, _ text: String, _ options: [String],
                                 correct: Int, _ explanation: String) -> QuizQuestion {
        QuizQuestion(id: id, text: text, options: options, correctIndex: correct, explanation: explanation)
    }

    // Nina's library: one published, one draft, one in review and one returned.
    static let creatorQuizzes: [CreatorQuiz] = [
        CreatorQuiz(id: "cq-mind-sprint", title: "Mind Sprint", category: .reasoning, difficulty: .medium,
                    timePerQuestion: 20, status: .published,
                    questions: [
                        question("a1", "What comes next in the sequence? 2, 4, 8, 16, ?", ["24", "30", "32", "64"], correct: 2, "Each number doubles."),
                        question("a2", "What comes next? 3, 6, 12, 24, ?", ["36", "42", "48", "60"], correct: 2, "Multiply by 2.")
                    ]),
        CreatorQuiz(id: "cq-extension", title: "Mind Sprint Extension", category: .reasoning, difficulty: .medium,
                    timePerQuestion: 20, status: .draft,
                    questions: [
                        question("b1", "What comes next? 1, 3, 7, 15, ?", ["23", "29", "31", "33"], correct: 2, "Double and add 1."),
                        question("b2", "Which number is missing? 7, 14, ?, 56", ["21", "28", "35", "42"], correct: 1, "Each number doubles."),
                        question("b3", "What comes next? 1, 4, 9, 16, ?", ["20", "25", "27", "32"], correct: 1, "Square numbers."),
                        question("b4", "What comes next? 2, 4, 8, 16, ?", ["24", "30", "32", "64"], correct: 2, "Each number doubles.")
                    ]),
        CreatorQuiz(id: "cq-word-masters", title: "Word Masters", category: .language, difficulty: .medium,
                    timePerQuestion: 20, status: .inReview,
                    questions: [
                        question("c1", "Which word means \"rapid\"?", ["Slow", "Quick", "Quiet", "Heavy"], correct: 1, "Rapid and quick both mean fast."),
                        question("c2", "Put in order: the / quickly / ran / dog", ["The dog ran quickly", "Quickly the ran dog", "Dog the quickly ran", "Ran dog the quickly"], correct: 0, "Subject, verb, adverb.")
                    ]),
        CreatorQuiz(id: "cq-memory-match", title: "Memory Match", category: .memory, difficulty: .easy,
                    timePerQuestion: 20, status: .returned,
                    questions: [
                        question("d1", "How many pairs are in an Easy memory round?", ["2", "4", "6", "8"], correct: 0, "Easy rounds use 2 pairs."),
                        QuizQuestion(id: "d6", text: "Which card matches the star?", options: ["Moon", "Star", "Sun", "Cloud"], correctIndex: 1, explanation: "")
                    ],
                    feedback: "Question 6: Explain why the correct pair matches. The answer is present, but its explanation is missing.")
    ]

    // Questions the mock AI hands back.
    static let aiDrafts: [QuizQuestion] = [
        QuizQuestion(id: "ai1", text: "What comes next in the sequence? 3, 6, 12, 24, ?", options: ["36", "42", "48", "60"], correctIndex: 2, explanation: "Each number doubles. 24 × 2 = 48."),
        QuizQuestion(id: "ai2", text: "Which number comes next? 1, 4, 9, 16, ?", options: ["20", "25", "27", "32"], correctIndex: 1, explanation: "These are square numbers."),
        QuizQuestion(id: "ai3", text: "What comes next? 5, 10, 20, 40, ?", options: ["60", "70", "80", "100"], correctIndex: 2, explanation: "Each number doubles."),
        QuizQuestion(id: "ai4", text: "Which number is missing? 2, 5, 8, ?, 14", options: ["10", "11", "12", "13"], correctIndex: 1, explanation: "Add 3 each time."),
        QuizQuestion(id: "ai5", text: "What comes next? 1, 1, 2, 3, 5, ?", options: ["6", "7", "8", "9"], correctIndex: 2, explanation: "Each number is the sum of the two before it."),
        QuizQuestion(id: "ai6", text: "What comes next? 100, 90, 81, 73, ?", options: ["64", "65", "66", "67"], correctIndex: 2, explanation: "Subtract 10, 9, 8, 7."),
        QuizQuestion(id: "ai7", text: "What comes next? 2, 6, 18, 54, ?", options: ["108", "144", "162", "216"], correctIndex: 2, explanation: "Multiply by 3."),
        QuizQuestion(id: "ai8", text: "Which number is missing? 4, 9, 16, ?, 36", options: ["20", "25", "30", "32"], correctIndex: 1, explanation: "Square numbers: 2², 3², 4², 5², 6²."),
        QuizQuestion(id: "ai9", text: "What comes next? 10, 7, 4, 1, ?", options: ["-1", "-2", "-3", "0"], correctIndex: 2, explanation: "Subtract 3 each time."),
        QuizQuestion(id: "ai10", text: "What comes next? 1, 2, 4, 7, 11, ?", options: ["14", "15", "16", "17"], correctIndex: 2, explanation: "Add 1, then 2, 3, 4, 5.")
    ]

    // MARK: Leaderboard

    private static let weeklyPlayers: [(String, Int)] = [
        ("Sam Patel", 8420), ("Mia Torres", 8180), ("Jo Chen", 7940), ("Lee Kim", 7610), ("Noah Ali", 7220)
    ]

    static func leaderboard(scope: LeaderboardScope, category: CategoryToken?) -> [LeaderboardEntry] {
        var players = weeklyPlayers
        // Other views of the board shuffle the numbers a little so they look different.
        switch scope {
        case .weekly: break
        case .allTime: players = players.map { ($0.0, $0.1 * 4 + 1200) }
        case .friends: players = [("Mia Torres", 5400), ("Jo Chen", 3100)]
        }
        if let category {
            let factor = Double(category.rawValue.count % 4 + 3) / 10
            players = players.map { ($0.0, Int(Double($0.1) * factor)) }
        }
        // Alex is part of the list so he can be highlighted.
        let alexXP = scope == .friends ? 2460 : (scope == .weekly ? 2460 : 9800)
        players.append(("Alex Morgan", category == nil ? alexXP : alexXP / 3))
        let sorted = players.sorted { $0.1 > $1.1 }
        return sorted.enumerated().map {
            LeaderboardEntry(id: $1.0, rank: $0 + 1, name: $1.0, xp: $1.1, isCurrentUser: $1.0 == "Alex Morgan")
        }
    }

    static func myRanking(scope: LeaderboardScope) -> MyRanking {
        switch scope {
        case .weekly: MyRanking(rank: 12, xp: 2460, placesGained: 3, xpToNext: 180)
        case .allTime: MyRanking(rank: 34, xp: 9800, placesGained: 1, xpToNext: 240)
        case .friends: MyRanking(rank: 2, xp: 2460, placesGained: 0, xpToNext: 2940)
        }
    }
}
