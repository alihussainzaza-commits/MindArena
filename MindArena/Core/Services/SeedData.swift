//
//  SeedData.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import Foundation

// Sample data so the screens have something to show while we're building the UI.
enum SeedData {
    // The five categories.
    static let categories: [Category] = [
        Category(id: "reasoning", name: "Reasoning",
                 detail: "Patterns, logic and number sequences",
                 token: .reasoning, icon: "puzzlepiece"),
        Category(id: "memory", name: "Memory",
                 detail: "Flip cards and find matching pairs",
                 token: .memory, icon: "square.stack.3d.up"),
        Category(id: "creativity", name: "Creativity",
                 detail: "Build ideas through short prompts",
                 token: .creativity, icon: "lightbulb"),
        Category(id: "language", name: "Language",
                 detail: "Words, meanings and sentence order",
                 token: .language, icon: "book"),
        Category(id: "general", name: "General knowledge",
                 detail: "Science, history and geography",
                 token: .general, icon: "globe")
    ]

    // A few quizzes per category.
    static let quizzes: [QuizSummary] = [
        QuizSummary(id: "mind-sprint", title: "Mind Sprint",
                    category: .reasoning, difficulty: .medium,
                    questionCount: 10, timePerQuestion: 20,
                    creatorName: "Nina Park", plays: 1284),
        QuizSummary(id: "pattern-builder", title: "Pattern Builder",
                    category: .reasoning, difficulty: .easy,
                    questionCount: 8, timePerQuestion: 20,
                    creatorName: "Nina Park", plays: 642),
        QuizSummary(id: "logic-ladder", title: "Logic Ladder",
                    category: .reasoning, difficulty: .hard,
                    questionCount: 10, timePerQuestion: 25,
                    creatorName: "Nina Park", plays: 410),
        QuizSummary(id: "word-masters", title: "Word Masters",
                    category: .language, difficulty: .medium,
                    questionCount: 12, timePerQuestion: 20,
                    creatorName: "Nina Park", plays: 520),
        QuizSummary(id: "memory-match", title: "Memory Match",
                    category: .memory, difficulty: .easy,
                    questionCount: 6, timePerQuestion: 0,
                    creatorName: "Nina Park", plays: 980),
        QuizSummary(id: "world-tour", title: "World Tour",
                    category: .general, difficulty: .medium,
                    questionCount: 10, timePerQuestion: 20,
                    creatorName: "Nina Park", plays: 733)
    ]

    static func quizzes(for token: CategoryToken) -> [QuizSummary] {
        quizzes.filter { $0.category == token }
    }

    // Sample accounts, one for each role.
    static let player = AppUser(
        id: "alex", displayName: "Alex Morgan",
        email: "alex.morgan@mindarena.app", role: .player,
        level: 7, totalXP: 2460, weeklyXP: 820, weeklyRank: 12,
        categoryXP: ["reasoning": 1400, "language": 520, "general": 540]
    )

    static let quizCreator = AppUser(
        id: "nina", displayName: "Nina Park",
        email: "nina.park@mindarena.app", role: .quizCreator,
        level: 9, totalXP: 4200, weeklyXP: 300, weeklyRank: 24
    )

    static let challengeHost = AppUser(
        id: "maya", displayName: "Maya Singh",
        email: "maya.singh@mindarena.app", role: .challengeHost,
        level: 8, totalXP: 3100, weeklyXP: 260, weeklyRank: 31
    )

    static let admin = AppUser(
        id: "taylor", displayName: "Taylor Brooks",
        email: "taylor.brooks@mindarena.app", role: .admin,
        level: 10, totalXP: 5200, weeklyXP: 140, weeklyRank: 48
    )

    static let allPersonas: [AppUser] = [player, quizCreator, challengeHost, admin]
}
