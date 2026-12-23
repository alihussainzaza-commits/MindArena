//
//  FirestoreQuizService.swift
//  MindArena
//
//  Created by Hamza Rasheed on 12/12/2026.
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

// The creator's quizzes saved in Firestore as quizzes/{id} with their
// questions in quizzes/{id}/questions. The admin review reads the same
// question fields. Leaderboards come from the xp on each users doc.
struct FirestoreQuizService: QuizServiceProtocol {
    // Previews have Firebase set up but nobody signed in, so they use samples.
    private var isFirebaseReady: Bool { FirebaseApp.app() != nil && Auth.auth().currentUser != nil }
    private var db: Firestore { Firestore.firestore() }
    private var quizzesRef: CollectionReference { db.collection("quizzes") }
    private var uid: String? { Auth.auth().currentUser?.uid }

    // MARK: Library

    func quizzes() async -> [CreatorQuiz] {
        guard isFirebaseReady, let uid else { return await MockQuizService.shared.quizzes() }
        do {
            let snapshot = try await quizzesRef.whereField("creatorId", isEqualTo: uid).getDocuments()
            var library: [(quiz: CreatorQuiz, updated: Date)] = []
            for document in snapshot.documents {
                let data = document.data()
                // Archived quizzes stay for old events but leave the library.
                guard data["status"] as? String != "archived" else { continue }
                let questions = try await questionsRef(document.documentID).getDocuments().documents
                if let quiz = Self.decode(data, id: document.documentID, questions: questions) {
                    library.append((quiz, (data["updatedAt"] as? Timestamp)?.dateValue() ?? .distantPast))
                }
            }
            return library.sorted { $0.updated > $1.updated }.map(\.quiz)
        } catch {
            return []
        }
    }

    // Saves the quiz and its questions. Questions that didn't change keep their
    // review result, edited ones need reviewing again.
    // Throws if it didn't save, so the editor doesn't say "Draft saved" when it wasn't.
    func save(_ quiz: CreatorQuiz) async throws {
        guard isFirebaseReady else { return try await MockQuizService.shared.save(quiz) }
        try await write(quiz, status: quiz.status == .returned ? .draft : quiz.status)
    }

    func submit(_ quiz: CreatorQuiz) async throws -> CreatorQuiz {
        guard isFirebaseReady else { return try await MockQuizService.shared.submit(quiz) }
        var submitted = quiz
        submitted.status = .inReview
        submitted.feedback = ""
        try await write(submitted, status: .inReview, resubmit: true)
        return submitted
    }

    // A quiz already used by an event is archived instead, so the event keeps working.
    func delete(_ id: String) async {
        guard isFirebaseReady else { return await MockQuizService.shared.delete(id) }
        let inTournament = try? await db.collection("tournaments").whereField("quizId", isEqualTo: id)
            .limit(to: 1).getDocuments()
        let inRoom = try? await db.collection("rooms").whereField("quizId", isEqualTo: id)
            .limit(to: 1).getDocuments()
        if inTournament?.documents.isEmpty == false || inRoom?.documents.isEmpty == false {
            try? await quizzesRef.document(id).updateData(["status": "archived"])
            return
        }
        let batch = db.batch()
        for question in (try? await questionsRef(id).getDocuments().documents) ?? [] {
            batch.deleteDocument(question.reference)
        }
        batch.deleteDocument(quizzesRef.document(id))
        try? await batch.commit()
    }

    // Real AI drafts from Gemini. Previews use the sample drafts.
    func generate(_ request: AIRequest) async throws -> [QuizQuestion] {
        guard isFirebaseReady else { return try await MockQuizService.shared.generate(request) }
        return try await AIQuestionService().generate(request, category: request.category, avoiding: request.avoid)
    }

    // MARK: Published quizzes

    // Only published quizzes can be played or used by hosts. Falls back to the
    // samples when nothing is published yet, so the app is never empty.
    func publishedQuizzes(in category: CategoryToken? = nil) async -> [QuizSummary] {
        let samples = category.map(SeedData.quizzes(for:)) ?? SeedData.quizzes
        guard isFirebaseReady else { return samples }
        var query: Query = quizzesRef.whereField("status", isEqualTo: QuizStatus.published.rawValue)
        if let category {
            query = query.whereField("category", isEqualTo: category.rawValue)
        }
        guard let snapshot = try? await query.getDocuments(), !snapshot.documents.isEmpty else { return samples }
        return snapshot.documents.compactMap { document in
            let data = document.data()
            guard let title = data["title"] as? String,
                  let token = (data["category"] as? String).flatMap(CategoryToken.init) else { return nil }
            return QuizSummary(id: document.documentID, title: title, category: token,
                               difficulty: (data["difficulty"] as? String).flatMap(Difficulty.init) ?? .medium,
                               questionCount: data["questionCount"] as? Int ?? 10,
                               timePerQuestion: data["timePerQuestion"] as? Int ?? 20,
                               creatorName: data["creatorName"] as? String ?? "Creator",
                               plays: data["plays"] as? Int ?? 0)
        }
        .sorted { $0.title < $1.title }
    }

    // MARK: Leaderboards

    func leaderboard(scope: LeaderboardScope, category: CategoryToken?) async -> [LeaderboardEntry] {
        guard isFirebaseReady, scope != .friends else {
            return await MockQuizService.shared.leaderboard(scope: scope, category: category)
        }
        return await ranked(scope: scope, category: category)
    }

    func myRanking(scope: LeaderboardScope, category: CategoryToken?) async -> MyRanking {
        guard isFirebaseReady, scope != .friends else {
            return await MockQuizService.shared.myRanking(scope: scope, category: category)
        }
        let board = await ranked(scope: scope, category: category)
        guard let index = board.firstIndex(where: \.isCurrentUser) else {
            return MyRanking(rank: board.count + 1, xp: 0, placesGained: 0, xpToNext: board.last.map { $0.xp + 1 } ?? 0)
        }
        let me = board[index]
        let next = index > 0 ? board[index - 1].xp - me.xp + 1 : 0
        return MyRanking(rank: me.rank, xp: me.xp, placesGained: 0, xpToNext: max(next, 0))
    }

    // Weekly, all time or one category, highest xp first. Bot practice xp
    // is never added to these fields, so it doesn't count.
    private func ranked(scope: LeaderboardScope, category: CategoryToken?, limit: Int = 100) async -> [LeaderboardEntry] {
        let field: String
        if let category {
            field = "categoryXP.\(category.rawValue)"
        } else {
            field = scope == .weekly ? "weeklyXP" : "totalXP"
        }
        guard let snapshot = try? await db.collection("users")
            .order(by: field, descending: true)
            .limit(to: limit)
            .getDocuments() else { return [] }

        let thisWeek = Date.now.weekID
        var players: [(id: String, name: String, xp: Int)] = []
        for document in snapshot.documents {
            let data = document.data()
            let role = data["role"] as? String
            guard role != UserRole.guest.rawValue, role != UserRole.admin.rawValue else { continue }
            var xp: Int
            if let category {
                xp = (data["categoryXP"] as? [String: Int])?[category.rawValue] ?? 0
            } else {
                xp = data[field] as? Int ?? 0
            }
            // XP saved in an older week (or before weeks were saved) counts as 0.
            // That's the weekly reset, it happens on Monday at midnight.
            if scope == .weekly, category == nil, data["weekId"] as? String != thisWeek {
                xp = 0
            }
            // Players with no XP aren't ranked.
            guard xp > 0 else { continue }
            players.append((document.documentID, data["displayName"] as? String ?? "Player", xp))
        }
        return players.sorted { $0.xp > $1.xp }.enumerated().map { index, player in
            LeaderboardEntry(id: player.id, rank: index + 1, name: player.name, xp: player.xp,
                             isCurrentUser: player.id == uid)
        }
    }

    // MARK: Helpers

    private func questionsRef(_ quizID: String) -> CollectionReference {
        quizzesRef.document(quizID).collection("questions")
    }

    private func write(_ quiz: CreatorQuiz, status: QuizStatus, resubmit: Bool = false) async throws {
        guard let uid else { throw QuizError.notSignedIn }
        let profile = try await db.collection("users").document(uid).getDocument().data()
        let quizRef = quizzesRef.document(quiz.id)
        let existing = try await questionsRef(quiz.id).getDocuments().documents
        let saved = Dictionary(uniqueKeysWithValues: existing.map { ($0.documentID, $0.data()) })

        let batch = db.batch()
        batch.setData([
            "title": quiz.title.trimmed,
            "category": quiz.category.rawValue,
            "difficulty": quiz.difficulty.rawValue,
            "timePerQuestion": quiz.timePerQuestion,
            "creatorId": uid,
            "creatorName": profile?["displayName"] as? String ?? "Creator",
            "status": status == .returned ? "draft" : status.rawValue,
            "questionCount": quiz.questions.count,
            "revisionOf": quiz.revisionOf ?? FieldValue.delete(),
            "updatedAt": FieldValue.serverTimestamp()
        ], forDocument: quizRef, merge: true)

        for (order, question) in quiz.questions.enumerated() {
            var data = Self.encode(question, difficulty: quiz.difficulty, order: order)
            let old = saved[question.id]
            let unchanged = old.map { Self.sameContent($0, data) } ?? false
            var review = unchanged ? (old?["reviewStatus"] as? String ?? "pending") : "pending"
            // Sending it again puts anything not approved back in the queue.
            if resubmit && review != "approved" { review = "pending" }
            data["reviewStatus"] = review
            data["reviewFeedback"] = review == "pending" ? "" : (old?["reviewFeedback"] as? String ?? "")
            batch.setData(data, forDocument: questionsRef(quiz.id).document(question.id), merge: true)
        }
        // Questions the creator deleted.
        for document in existing where !quiz.questions.contains(where: { $0.id == document.documentID }) {
            batch.deleteDocument(document.reference)
        }
        try await batch.commit()
    }

    private static func sameContent(_ old: [String: Any], _ new: [String: Any]) -> Bool {
        old["text"] as? String == new["text"] as? String
            && old["options"] as? [String] == new["options"] as? [String]
            && old["correctIndex"] as? Int == new["correctIndex"] as? Int
            && old["explanation"] as? String == new["explanation"] as? String
            && (old["media"] as? [String: String])?["url"] == (new["media"] as? [String: String])?["url"]
    }

    // MARK: Firestore mapping

    static func encode(_ question: QuizQuestion, difficulty: Difficulty, order: Int) -> [String: Any] {
        var data: [String: Any] = [
            "order": order,
            "text": question.text.trimmed,
            "options": question.options.map(\.trimmed),
            "correctIndex": question.correctIndex,
            "explanation": question.explanation.trimmed,
            "difficulty": difficulty.rawValue,
            "source": question.isAIGenerated ? "ai" : "creator"
        ]
        if let media = question.media {
            data["media"] = ["url": media.url, "type": media.kind.rawValue, "altText": media.altText]
        } else {
            data["media"] = FieldValue.delete()
        }
        return data
    }

    private static func decode(_ data: [String: Any], id: String,
                               questions: [QueryDocumentSnapshot]) -> CreatorQuiz? {
        guard let title = data["title"] as? String,
              let category = (data["category"] as? String).flatMap(CategoryToken.init) else { return nil }

        let sorted = questions.sorted {
            ($0.data()["order"] as? Int ?? 0, $0.documentID) < ($1.data()["order"] as? Int ?? 0, $1.documentID)
        }
        var feedback: [String] = []
        let items: [QuizQuestion] = sorted.map { document in
            let item = document.data()
            if item["reviewStatus"] as? String == "rejected", let note = item["reviewFeedback"] as? String, !note.isEmpty {
                feedback.append(note)
            }
            var media: QuestionMedia?
            if let saved = item["media"] as? [String: Any],
               let kind = (saved["type"] as? String).flatMap(MediaKind.init) {
                media = QuestionMedia(kind: kind, altText: saved["altText"] as? String ?? "",
                                      url: saved["url"] as? String ?? "")
            }
            return QuizQuestion(id: document.documentID,
                                text: item["text"] as? String ?? "",
                                options: item["options"] as? [String] ?? ["", "", "", ""],
                                correctIndex: item["correctIndex"] as? Int ?? 0,
                                explanation: item["explanation"] as? String ?? "",
                                media: media,
                                isAIGenerated: item["source"] as? String == "ai")
        }

        // The review sends a quiz back as a draft. If a question was rejected we
        // show it as returned with the admin's feedback.
        var status = (data["status"] as? String).flatMap(QuizStatus.init) ?? .draft
        if status == .draft && !feedback.isEmpty { status = .returned }
        return CreatorQuiz(id: id, title: title, category: category,
                           difficulty: (data["difficulty"] as? String).flatMap(Difficulty.init) ?? .medium,
                           timePerQuestion: data["timePerQuestion"] as? Int ?? 20,
                           status: status, questions: items,
                           feedback: feedback.joined(separator: " "),
                           revisionOf: data["revisionOf"] as? String)
    }
}
