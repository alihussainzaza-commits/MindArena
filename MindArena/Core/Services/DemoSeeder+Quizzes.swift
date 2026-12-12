//
//  DemoSeeder+Quizzes.swift
//  MindArena
//
//  Created by Hamza Rasheed on 12/12/2026.
//

import Foundation
import FirebaseFirestore

// Published quizzes and leaderboard players for the debug "Seed demo data" button.
// Runs after the review seed, so Nina's quizzes that are waiting for review stay as they are.
extension DemoSeeder {
    private static let generalQuestions: [QuizQuestion] = [
        QuizQuestion(id: "gk1", text: "Which planet is known as the Red Planet?",
                     options: ["Venus", "Mars", "Jupiter", "Saturn"], correctIndex: 1,
                     explanation: "Iron oxide on its surface makes Mars look red."),
        QuizQuestion(id: "gk2", text: "What is the largest ocean on Earth?",
                     options: ["Atlantic", "Indian", "Arctic", "Pacific"], correctIndex: 3,
                     explanation: "The Pacific covers about a third of the planet."),
        QuizQuestion(id: "gk3", text: "Which gas do plants take in from the air?",
                     options: ["Oxygen", "Nitrogen", "Carbon dioxide", "Helium"], correctIndex: 2,
                     explanation: "Plants use carbon dioxide for photosynthesis."),
        QuizQuestion(id: "gk4", text: "How many continents are there?",
                     options: ["5", "6", "7", "8"], correctIndex: 2,
                     explanation: "Africa, Antarctica, Asia, Australia, Europe, North and South America."),
        QuizQuestion(id: "gk5", text: "What is the capital city of Japan?",
                     options: ["Osaka", "Kyoto", "Tokyo", "Nagoya"], correctIndex: 2,
                     explanation: "Tokyo has been the capital since 1868.")
    ]

    // Weekly and all-time numbers from the prototype's leaderboard.
    private static let boardPlayers: [(id: String, name: String, level: Int, weekly: Int, total: Int, reasoning: Int)] = [
        ("demo-sam", "Sam Patel", 8, 8420, 21400, 9100),
        ("demo-mia", "Mia Torres", 10, 8180, 25300, 7600),
        ("demo-jo", "Jo Chen", 6, 7940, 15800, 8200),
        ("demo-lee", "Lee Kim", 9, 7610, 19900, 6900),
        ("demo-noah", "Noah Ali", 7, 7220, 14600, 5300)
    ]

    static func seedQuizzesAndLeaderboard() async throws {
        let db = Firestore.firestore()
        let ninaID = try await db.collection("users").whereField("email", isEqualTo: SeedData.quizCreator.email)
            .limit(to: 1).getDocuments().documents.first?.documentID ?? "demo-creator"
        let batch = db.batch()

        // Published quizzes hosts and players can use.
        let mindSprint = SeedData.liveQuestions.map {
            QuizQuestion(id: $0.id, text: $0.text, options: $0.options,
                         correctIndex: $0.correctIndex, explanation: $0.explanation)
        }
        let published: [(summary: QuizSummary, questions: [QuizQuestion])] = SeedData.quizzes.compactMap { quiz in
            switch quiz.id {
            case "mind-sprint": (quiz, mindSprint)
            case "pattern-builder": (quiz, Array(SeedData.aiDrafts.prefix(5)))
            case "logic-ladder": (quiz, Array(SeedData.aiDrafts.suffix(5)))
            case "world-tour": (quiz, generalQuestions)
            default: nil
            }
        }
        for (quiz, questions) in published {
            let quizRef = db.collection("quizzes").document(quiz.id)
            batch.setData([
                "title": quiz.title,
                "category": quiz.category.rawValue,
                "difficulty": quiz.difficulty.rawValue,
                "timePerQuestion": quiz.timePerQuestion,
                "creatorId": ninaID,
                "creatorName": quiz.creatorName,
                "status": QuizStatus.published.rawValue,
                "questionCount": questions.count,
                "plays": quiz.plays,
                "updatedAt": FieldValue.serverTimestamp()
            ], forDocument: quizRef, merge: true)
            for (order, question) in questions.enumerated() {
                var data = FirestoreQuizService.encode(question, difficulty: quiz.difficulty, order: order)
                data["media"] = nil
                data["reviewStatus"] = ReviewStatus.approved.rawValue
                data["reviewFeedback"] = ""
                batch.setData(data, forDocument: quizRef.collection("questions").document(question.id))
            }
        }
        // The review seed's single Mind Sprint question is replaced by the full set.
        batch.deleteDocument(db.collection("quizzes").document("mind-sprint").collection("questions").document("rq7"))

        // Other players so the leaderboard has people on it.
        let week = Date.now.weekID
        for player in boardPlayers {
            batch.setData([
                "displayName": player.name,
                "email": "",
                "role": UserRole.player.rawValue,
                "isGuest": false,
                "level": player.level,
                "weeklyXP": player.weekly,
                "weekId": week,
                "totalXP": player.total,
                "categoryXP": ["reasoning": player.reasoning, "general": player.total / 5]
            ], forDocument: db.collection("users").document(player.id), merge: true)
        }
        // Alex keeps his own xp but is counted in this week.
        if let alexID = try await db.collection("users").whereField("email", isEqualTo: SeedData.player.email)
            .limit(to: 1).getDocuments().documents.first?.documentID {
            batch.setData([
                "weeklyXP": SeedData.player.weeklyXP,
                "weekId": week,
                "categoryXP": ["reasoning": 1200, "language": 400, "general": 860]
            ], forDocument: db.collection("users").document(alexID), merge: true)
        }
        try await batch.commit()
    }
}
