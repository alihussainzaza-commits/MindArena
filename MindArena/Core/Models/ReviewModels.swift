//
//  ReviewModels.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import Foundation

enum ReviewStatus: String, Codable, CaseIterable, Identifiable {
    case pending, approved, rejected

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pending: "Pending"
        case .approved: "Approved"
        case .rejected: "Rejected"
        }
    }
}

// Who wrote the question: the creator, or an AI draft the creator checked.
enum QuestionSource: String, Codable {
    case creator, ai

    var title: String {
        switch self {
        case .creator: "Creator-made"
        case .ai: "AI-assisted"
        }
    }
}

// A question waiting for (or past) admin review.
struct ReviewQuestion: Identifiable, Hashable {
    let id: String
    var quizTitle: String
    var creatorName: String
    var category: CategoryToken
    var difficulty: Difficulty
    var source: QuestionSource
    var text: String
    var options: [String]
    var correctIndex: Int
    var explanation: String
    var status: ReviewStatus = .pending
    var feedback: String = ""
    // Where the question lives in Firestore and who to notify about it.
    var quizId: String = ""
    var creatorId: String = ""
    // Image, audio or video attached by the creator.
    var media: QuestionMedia?

    var categoryName: String {
        SeedData.categories.first { $0.token == category }?.name ?? category.rawValue.capitalized
    }

    // e.g. "AI-ASSISTED · REASONING · MEDIUM"
    var sourceLine: String {
        "\(source.title) · \(categoryName) · \(difficulty.title)"
    }
}

// One line in the audit log: who did what, why, and when.
struct AuditEntry: Identifiable, Hashable {
    let id: String
    var actor: String
    var action: String
    var reason: String
    var date: Date
}

// A problem a player found in a question.
struct QuestionReport: Identifiable, Hashable {
    enum Reason: String, CaseIterable, Identifiable {
        case wrongAnswer = "The answer is wrong"
        case unclear = "The question is unclear"
        case inappropriate = "It isn't appropriate"
        case other = "Something else"

        var id: String { rawValue }
    }

    let id: String
    var question: String
    var answer: String
    var quizTitle: String
    var reason: String
    var reporterName: String
    var date: Date
}

// The three things an admin ticks before approving.
enum QualityCheck: String, CaseIterable, Identifiable {
    case verified = "Answer and explanation verified"
    case wording = "Clear wording and appropriate difficulty"
    case clean = "No duplicate or inappropriate content"

    var id: String { rawValue }
}

// Numbers for the admin dashboard.
struct AdminOverview: Hashable {
    var toReview = 0
    var reports = 0
    var creatorQuestions = 0
    var aiDrafts = 0
    var roleRequests = 0
}
