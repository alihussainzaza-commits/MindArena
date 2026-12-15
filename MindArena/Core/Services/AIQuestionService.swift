//
//  AIQuestionService.swift
//  MindArena
//
//  Created by Hamza Rasheed on 15/12/2026.
//

import Foundation
import FirebaseCore
import FirebaseAILogic

// Makes quiz questions with Gemini through Firebase AI Logic. The key stays
// in Firebase, so nothing secret is in the app or the repo.
// Every question comes back as a draft and still needs the creator and the admin.
struct AIQuestionService {
    // Change here when Firebase moves to a newer model.
    static let modelName = "gemini-3.8-flash"

    // The JSON shape we ask Gemini for, so we never have to parse free text.
    private static let schema = Schema.array(items: .object(properties: [
        "text": .string(description: "The question, one sentence"),
        "options": .array(items: .string(), description: "Exactly four answer options", minItems: 4, maxItems: 4),
        "correctIndex": .integer(description: "Index 0 to 3 of the correct option"),
        "explanation": .string(description: "One short sentence on why the answer is right")
    ]))

    private struct Draft: Decodable {
        let text: String
        let options: [String]
        let correctIndex: Int
        let explanation: String
    }

    func generate(_ request: AIRequest, category: CategoryToken?, avoiding existing: [String] = []) async throws -> [QuizQuestion] {
        guard FirebaseApp.app() != nil else { throw AIError.unavailable }
        let model = FirebaseAI.firebaseAI(backend: .googleAI()).generativeModel(
            modelName: Self.modelName,
            generationConfig: GenerationConfig(responseMIMEType: "application/json", responseSchema: Self.schema)
        )
        let response = try await model.generateContent(Self.prompt(for: request, category: category, avoiding: existing))
        guard let data = response.text?.data(using: .utf8) else { throw AIError.unavailable }
        let drafts = try JSONDecoder().decode([Draft].self, from: data)
        let questions = Self.validQuestions(from: drafts)
        guard !questions.isEmpty else { throw AIError.unavailable }
        return Array(questions.prefix(request.count))
    }

    static func prompt(for request: AIRequest, category: CategoryToken?, avoiding existing: [String]) -> String {
        var lines = [
            "Write \(request.count) multiple-choice quiz questions for a learning app used by people aged 14 to 36.",
            "Topic: \(request.topic.trimmed)",
            "Difficulty: \(request.difficulty.title) (\(request.difficulty.blurb.lowercased())).",
            "Each question has exactly four options and only one correct answer. Keep wording clear and short.",
            "Use English only, no religious or offensive content, and only facts you are sure of."
        ]
        if let category { lines.append("Category: \(category.rawValue).") }
        if !existing.isEmpty {
            lines.append("Do not repeat these questions: " + existing.joined(separator: " | "))
        }
        return lines.joined(separator: "\n")
    }

    // Drops anything broken, e.g. the wrong number of options or a bad answer index.
    private static func validQuestions(from drafts: [Draft]) -> [QuizQuestion] {
        drafts.compactMap { draft in
            let options = draft.options.map(\.trimmed)
            guard !draft.text.trimmed.isEmpty, options.count == 4, options.allSatisfy({ !$0.isEmpty }),
                  Set(options).count == 4, (0..<4).contains(draft.correctIndex) else { return nil }
            return QuizQuestion(id: UUID().uuidString, text: draft.text.trimmed, options: options,
                                correctIndex: draft.correctIndex, explanation: draft.explanation.trimmed,
                                isAIGenerated: true)
        }
    }
}
