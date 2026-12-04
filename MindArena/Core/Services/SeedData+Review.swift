//
//  SeedData+Review.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import Foundation

extension SeedData {
    static let adminOverview = AdminOverview(
        toReview: 18, reports: 3, onlineNow: 42,
        creatorQuestions: 12, aiDrafts: 6,
        reportedQuestions: 2, roomReports: 1,
        creatorRequests: 2, adminInvites: 1
    )

    // Questions waiting for review, from Nina's quizzes.
    static let reviewQueue: [ReviewQuestion] = [
        ReviewQuestion(id: "rq1", quizTitle: "Mind Sprint Extension", creatorName: "Nina Park",
                       category: .reasoning, difficulty: .medium, source: .ai,
                       text: "What comes next in the sequence? 3, 6, 12, 24, ?",
                       options: ["36", "42", "48", "60"], correctIndex: 2,
                       explanation: "Each number doubles. 24 × 2 = 48."),
        ReviewQuestion(id: "rq2", quizTitle: "Mind Sprint Extension", creatorName: "Nina Park",
                       category: .reasoning, difficulty: .medium, source: .ai,
                       text: "Which number is missing? 7, 14, ?, 56",
                       options: ["21", "28", "35", "42"], correctIndex: 1,
                       explanation: "Each number doubles."),
        ReviewQuestion(id: "rq3", quizTitle: "Mind Sprint Extension", creatorName: "Nina Park",
                       category: .reasoning, difficulty: .hard, source: .ai,
                       text: "What comes next? 1, 3, 7, 15, ?",
                       options: ["23", "29", "31", "33"], correctIndex: 2,
                       explanation: "Double and add 1."),
        ReviewQuestion(id: "rq4", quizTitle: "Word Masters", creatorName: "Nina Park",
                       category: .language, difficulty: .medium, source: .creator,
                       text: "Which word is a synonym of \"rapid\"?",
                       options: ["Slow", "Quick", "Quiet", "Heavy"], correctIndex: 1,
                       explanation: "Rapid and quick both mean fast."),
        ReviewQuestion(id: "rq5", quizTitle: "Word Masters", creatorName: "Nina Park",
                       category: .language, difficulty: .easy, source: .creator,
                       text: "Put in order: \"the / quickly / ran / dog\"",
                       options: ["The dog ran quickly", "Quickly the ran dog", "Dog the quickly ran", "Ran dog the quickly"],
                       correctIndex: 0,
                       explanation: "Subject, verb, then adverb."),
        ReviewQuestion(id: "rq6", quizTitle: "Memory Match", creatorName: "Nina Park",
                       category: .memory, difficulty: .easy, source: .creator,
                       text: "How many pairs are in an Easy memory round?",
                       options: ["2", "4", "6", "8"], correctIndex: 0,
                       explanation: "", status: .rejected,
                       feedback: "Add an explanation to question 6."),
        ReviewQuestion(id: "rq7", quizTitle: "Mind Sprint", creatorName: "Nina Park",
                       category: .reasoning, difficulty: .medium, source: .creator,
                       text: "What comes next in the sequence? 2, 4, 8, 16, ?",
                       options: ["24", "30", "32", "64"], correctIndex: 2,
                       explanation: "Each number doubles.", status: .approved)
    ]

    static let auditLog: [AuditEntry] = [
        AuditEntry(id: "a1", actor: "Taylor Brooks", action: "Approved 10 Mind Sprint questions",
                   reason: "Quality checks passed", date: .now.addingTimeInterval(-3 * 3600)),
        AuditEntry(id: "a2", actor: "Taylor Brooks", action: "Returned Memory Match for edits",
                   reason: "Add an explanation to question 6.", date: .now.addingTimeInterval(-26 * 3600))
    ]
}
