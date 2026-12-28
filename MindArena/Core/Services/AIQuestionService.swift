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
    // Change here when Firebase moves to a newer model. The free tier is sometimes
    // busy, so if the main model fails we try the lighter one before giving up.
    static let modelNames = ["gemini-3.8-flash", "gemini-3.5-flash-lite"]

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
        let prompt = Self.prompt(for: request, category: category, avoiding: existing)
        var lastError: Error = AIError.unavailable
        for name in Self.modelNames {
            do {
                return try await ask(name, prompt: prompt, count: request.count, avoiding: existing)
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    private func ask(_ modelName: String, prompt: String, count: Int, avoiding existing: [String]) async throws -> [QuizQuestion] {
        let model = FirebaseAI.firebaseAI(backend: .googleAI()).generativeModel(
            modelName: modelName,
            // Low thinking keeps it quick, quiz questions don't need deep reasoning.
            generationConfig: GenerationConfig(responseMIMEType: "application/json", responseSchema: Self.schema,
                                               thinkingConfig: ThinkingConfig(thinkingLevel: .low)),
            // Give up after 45s instead of the default 3 minutes so the creator isn't stuck waiting.
            requestOptions: RequestOptions(timeout: 45)
        )
        let response = try await model.generateContent(prompt)
        guard let data = response.text?.data(using: .utf8) else { throw AIError.unavailable }
        let questions = try Self.questions(from: data, avoiding: existing)
        guard !questions.isEmpty else { throw AIError.unavailable }
        return Array(questions.prefix(count))
    }

    static func prompt(for request: AIRequest, category: CategoryToken?, avoiding existing: [String]) -> String {
        var lines = [
            "Write \(request.count) multiple-choice quiz questions for a learning app used by people aged 14 to 36.",
            "What the quiz creator asked for: \(request.topic.trimmed)",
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

    // Drops anything broken, e.g. the wrong number of options or a bad answer index,
    // and questions the quiz already has.
    static func questions(from data: Data, avoiding existing: [String] = []) throws -> [QuizQuestion] {
        var texts = Set(existing.map { $0.trimmed.lowercased() })
        return try JSONDecoder().decode([Draft].self, from: data).compactMap { draft in
            let question = QuizQuestion(id: UUID().uuidString, text: draft.text.trimmed,
                                        options: draft.options.map(\.trimmed), correctIndex: draft.correctIndex,
                                        explanation: draft.explanation.trimmed, isAIGenerated: true)
            guard question.options.count == 4, question.isComplete, (0..<4).contains(question.correctIndex),
                  texts.insert(question.text.lowercased()).inserted else { return nil }
            return question
        }
    }
}
