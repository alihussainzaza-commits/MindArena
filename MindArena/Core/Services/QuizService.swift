//
//  QuizService.swift
//  MindArena
//
//  Created by Hamza Rasheed on 04/12/2026.
//

import Foundation

// A creator's quizzes, AI drafts and the leaderboards.
protocol QuizServiceProtocol: Sendable {
    func quizzes() async -> [CreatorQuiz]
    func save(_ quiz: CreatorQuiz) async throws
    func delete(_ id: String) async
    func submit(_ quiz: CreatorQuiz) async throws -> CreatorQuiz
    func generate(_ request: AIRequest) async throws -> [QuizQuestion]
    func leaderboard(scope: LeaderboardScope, category: CategoryToken?) async -> [LeaderboardEntry]
    func myRanking(scope: LeaderboardScope, category: CategoryToken?) async -> MyRanking
}

// MARK: - Test version

// Keeps quizzes in memory so edits show up on every screen.
@MainActor
final class MockQuizService: QuizServiceProtocol {
    static let shared = MockQuizService()

    private var library = SeedData.creatorQuizzes
    // Turned on from the AI studio to test the failure screen.
    var simulateAIFailure = false

    func quizzes() async -> [CreatorQuiz] { library }

    func save(_ quiz: CreatorQuiz) async throws {
        if let index = library.firstIndex(where: { $0.id == quiz.id }) {
            library[index] = quiz
        } else {
            library.insert(quiz, at: 0)
        }
    }

    func delete(_ id: String) async {
        library.removeAll { $0.id == id }
    }

    func submit(_ quiz: CreatorQuiz) async throws -> CreatorQuiz {
        var submitted = quiz
        submitted.status = .inReview
        submitted.feedback = ""
        try await save(submitted)
        return submitted
    }

    func generate(_ request: AIRequest) async throws -> [QuizQuestion] {
        try await Task.sleep(for: .milliseconds(800))
        if simulateAIFailure { throw AIError.unavailable }
        return Array(SeedData.aiDrafts.prefix(request.count)).map { draft in
            var question = draft
            question.isAIGenerated = true
            return question
        }
    }

    func leaderboard(scope: LeaderboardScope, category: CategoryToken?) async -> [LeaderboardEntry] {
        SeedData.leaderboard(scope: scope, category: category)
    }

    func myRanking(scope: LeaderboardScope, category: CategoryToken?) async -> MyRanking {
        SeedData.myRanking(scope: scope)
    }
}
