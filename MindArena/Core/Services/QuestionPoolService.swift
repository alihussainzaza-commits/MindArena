//
//  QuestionPoolService.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 28/12/2026.
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

// The question pool of a category: our own bank, plus every question
// an admin approved in a published quiz.
enum QuestionPoolService {
    private static var uid: String? { FirebaseApp.app() == nil ? nil : Auth.auth().currentUser?.uid }
    private static var history: QuestionHistory { QuestionHistory(uid: uid) }

    static func questions(in category: CategoryToken) async -> [LiveQuestion] {
        var pool = QuestionBank.questions(in: category)
        let rooms = FirestoreRoomService()
        guard rooms.syncsLive else { return pool }
        // A few quizzes are enough, reading all of them would be slow.
        for quiz in await FirestoreQuizService().publishedQuizzes(in: category).shuffled().prefix(6) {
            pool += await rooms.quizQuestions(quiz.id, category: category)
        }
        return QuestionPool.unique(pool)
    }

    // Random questions, starting with ones this player hasn't had.
    static func draw(_ count: Int, in category: CategoryToken, level: Difficulty? = nil) async -> [LiveQuestion] {
        var pool = await questions(in: category)
        let seen = history.seen
        if let level {
            // Stays on the chosen level as long as it has enough new questions.
            let matching = pool.filter { $0.difficulty == level }
            if matching.filter({ !seen.contains($0.id) }).count >= count { pool = matching }
        }
        var generator = SystemRandomNumberGenerator()
        return QuestionPool.draw(count, from: pool, seen: seen, using: &generator)
    }

    static func markSeen(_ questions: [LiveQuestion]) {
        history.add(questions.map(\.id))
    }

    // MARK: Saving a mix with a room or tournament, so every phone gets the same questions

    static func encode(_ questions: [LiveQuestion]) -> [[String: Any]] {
        questions.map {
            var data: [String: Any] = ["id": $0.id, "text": $0.text, "options": $0.options,
                                       "correctIndex": $0.correctIndex, "explanation": $0.explanation,
                                       "difficulty": $0.difficulty.rawValue]
            if let media = $0.media {
                data["media"] = ["type": media.kind.rawValue, "url": media.url, "altText": media.altText]
            }
            return data
        }
    }

    static func decode(_ saved: Any?, category: CategoryToken) -> [LiveQuestion] {
        (saved as? [[String: Any]] ?? []).compactMap { data in
            (data["id"] as? String).flatMap { decode(data, id: $0, category: category) }
        }
    }

    static func decode(_ data: [String: Any], id: String, category: CategoryToken) -> LiveQuestion? {
        guard let text = data["text"] as? String,
              let options = data["options"] as? [String], options.count == 4,
              let correct = data["correctIndex"] as? Int, options.indices.contains(correct) else { return nil }
        var media: QuestionMedia?
        if let saved = data["media"] as? [String: Any],
           let kind = (saved["type"] as? String).flatMap(MediaKind.init),
           let url = saved["url"] as? String, !url.isEmpty {
            media = QuestionMedia(kind: kind, altText: saved["altText"] as? String ?? "", url: url)
        }
        return LiveQuestion(id: id, text: text, options: options, correctIndex: correct,
                            explanation: data["explanation"] as? String ?? "", category: category,
                            difficulty: (data["difficulty"] as? String).flatMap(Difficulty.init) ?? .medium, media: media)
    }
}
