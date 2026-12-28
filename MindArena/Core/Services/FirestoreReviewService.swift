//
//  FirestoreReviewService.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 12/12/2026.
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

// Question review saved in Firestore. Questions live in
// quizzes/{quizId}/questions/{id} and every decision goes into auditLog.
struct FirestoreReviewService: ReviewServiceProtocol {
    // Previews have Firebase set up but nobody signed in, so they use samples.
    private var isFirebaseReady: Bool { FirebaseApp.app() != nil && Auth.auth().currentUser != nil }
    private var db: Firestore { Firestore.firestore() }

    // MARK: Queue

    func queue() async -> [ReviewQuestion] {
        guard isFirebaseReady else { return await MockReviewService.shared.queue() }
        do {
            // Reads the questions of every quiz in one query.
            let snapshot = try await db.collectionGroup("questions").getDocuments()
            var quizzes: [String: [String: Any]] = [:]
            var found: [ReviewQuestion] = []
            for document in snapshot.documents {
                guard let quizRef = document.reference.parent.parent else { continue }
                if quizzes[quizRef.documentID] == nil {
                    quizzes[quizRef.documentID] = try await quizRef.getDocument().data() ?? [:]
                }
                let quiz = quizzes[quizRef.documentID] ?? [:]
                if let question = Self.decode(document.data(), id: document.documentID,
                                              quizId: quizRef.documentID, quiz: quiz) {
                    // The creator hasn't sent this quiz for review yet.
                    if question.status == .pending && !Self.isInReview(quiz) { continue }
                    found.append(question)
                }
            }
            return found.sorted { $0.quizTitle == $1.quizTitle ? $0.id < $1.id : $0.quizTitle < $1.quizTitle }
        } catch {
            return []
        }
    }

    func overview() async -> AdminOverview {
        guard isFirebaseReady else { return await MockReviewService.shared.overview() }
        let pending = await queue().filter { $0.status == .pending }
        let reports = await count(db.collection("reports").whereField("status", isEqualTo: "open"))
        let requests = await count(db.collection("roleRequests").whereField("status", isEqualTo: "pending"))
        return AdminOverview(toReview: pending.count, reports: reports,
                             creatorQuestions: pending.filter { $0.source == .creator }.count,
                             aiDrafts: pending.filter { $0.source == .ai }.count, roleRequests: requests)
    }

    // MARK: Decisions

    func approve(_ question: ReviewQuestion, by admin: String) async throws -> ReviewQuestion {
        guard isFirebaseReady else { return try await MockReviewService.shared.approve(question, by: admin) }
        let quizRef = db.collection("quizzes").document(question.quizId)
        // The creator may have taken it back since the queue was loaded.
        let quizData = try await quizRef.getDocument().data() ?? [:]
        guard Self.isInReview(quizData) else { throw ReviewError.notInReview }
        let replaces = (quizData["revisionOf"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        var updated = question
        updated.status = .approved
        updated.feedback = ""
        try await saveDecision(updated, by: admin)

        // The quiz is only published once every one of its questions is approved.
        let questions = try await questionsRef(question.quizId).getDocuments().documents
        let allApproved = questions.allSatisfy {
            $0.documentID == question.id || ($0.data()["reviewStatus"] as? String) == ReviewStatus.approved.rawValue
        }
        if allApproved {
            try await quizRef.updateData(["status": "published"])
            // A new version takes over from the old one. Archived quizzes still work
            // for rooms and tournaments that already use them.
            if let replaces {
                try? await db.collection("quizzes").document(replaces).updateData(["status": "archived"])
            }
        }

        try await record(admin: admin, action: "approveQuestion",
                         summary: "Approved \"\(question.text)\" in \(question.quizTitle)",
                         target: "quizzes/\(question.quizId)/questions/\(question.id)",
                         reason: "Quality checks passed")
        await NotificationSender.send(
            to: question.creatorId, icon: allApproved ? "checkmark.seal.fill" : "checkmark.seal",
            title: allApproved ? "\(question.quizTitle) is published" : "Question approved",
            body: allApproved
                ? (replaces == nil ? "Every question passed review. Hosts can now use your quiz."
                                   : "The new version passed review and replaced the old one.")
                : "A \(question.quizTitle) question was approved."
        )
        return updated
    }

    func reject(_ question: ReviewQuestion, feedback: String, by admin: String) async throws -> ReviewQuestion {
        let trimmed = feedback.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ReviewError.feedbackRequired }
        guard isFirebaseReady else {
            return try await MockReviewService.shared.reject(question, feedback: trimmed, by: admin)
        }
        // Without this, an old copy of the queue could take a published quiz offline.
        let quizData = try await db.collection("quizzes").document(question.quizId).getDocument().data() ?? [:]
        guard Self.isInReview(quizData) else { throw ReviewError.notInReview }
        var updated = question
        updated.status = .rejected
        updated.feedback = trimmed
        try await saveDecision(updated, by: admin)
        // A rejected question sends the quiz back to the creator as a draft.
        try await db.collection("quizzes").document(question.quizId).updateData(["status": "draft"])

        try await record(admin: admin, action: "rejectQuestion",
                         summary: "Returned a \(question.quizTitle) question to \(question.creatorName)",
                         target: "quizzes/\(question.quizId)/questions/\(question.id)",
                         reason: trimmed)
        await NotificationSender.send(to: question.creatorId, icon: "arrow.uturn.backward",
                                      title: "\(question.quizTitle) needs edits", body: trimmed)
        return updated
    }

    // MARK: Audit log

    func auditLog() async -> [AuditEntry] {
        guard isFirebaseReady else { return await MockReviewService.shared.auditLog() }
        let snapshot = try? await db.collection("auditLog")
            .order(by: "createdAt", descending: true)
            .limit(to: 50)
            .getDocuments()
        return (snapshot?.documents ?? []).map { document in
            let data = document.data()
            return AuditEntry(id: document.documentID,
                              actor: data["actorName"] as? String ?? "Admin",
                              action: data["summary"] as? String ?? Self.describe(data["action"] as? String),
                              reason: data["reason"] as? String ?? "",
                              date: (data["createdAt"] as? Timestamp)?.dateValue() ?? .now)
        }
    }

    // MARK: Reports

    func report(_ report: QuestionReport) async throws {
        guard isFirebaseReady else { return try await MockReviewService.shared.report(report) }
        try await db.collection("reports").addDocument(data: [
            "reporterId": Auth.auth().currentUser?.uid ?? "",
            "reporterName": report.reporterName,
            "question": report.question,
            "answer": report.answer,
            "quizTitle": report.quizTitle,
            "reason": report.reason,
            "status": "open",
            "createdAt": FieldValue.serverTimestamp()
        ])
    }

    func openReports() async -> [QuestionReport] {
        guard isFirebaseReady else { return await MockReviewService.shared.openReports() }
        let snapshot = try? await db.collection("reports").whereField("status", isEqualTo: "open").getDocuments()
        return (snapshot?.documents ?? []).compactMap { document in
            let data = document.data()
            guard let question = data["question"] as? String else { return nil }
            return QuestionReport(id: document.documentID, question: question,
                                  answer: data["answer"] as? String ?? "",
                                  quizTitle: data["quizTitle"] as? String ?? "Quiz",
                                  reason: data["reason"] as? String ?? "",
                                  reporterName: data["reporterName"] as? String ?? "Player",
                                  date: (data["createdAt"] as? Timestamp)?.dateValue() ?? .now)
        }
        .sorted { $0.date > $1.date }
    }

    func closeReport(_ report: QuestionReport, by admin: String) async throws {
        guard isFirebaseReady else { return try await MockReviewService.shared.closeReport(report, by: admin) }
        try await db.collection("reports").document(report.id).updateData(["status": "closed"])
        try await record(admin: admin, action: "closeReport", summary: "Closed a report about \"\(report.question)\"",
                         target: "reports/\(report.id)", reason: report.reason)
    }

    // MARK: Helpers

    private static func isInReview(_ quiz: [String: Any]) -> Bool {
        quiz["status"] as? String == QuizStatus.inReview.rawValue
    }

    private func questionsRef(_ quizId: String) -> CollectionReference {
        db.collection("quizzes").document(quizId).collection("questions")
    }

    private func saveDecision(_ question: ReviewQuestion, by admin: String) async throws {
        try await questionsRef(question.quizId).document(question.id).updateData([
            "reviewStatus": question.status.rawValue,
            "reviewFeedback": question.feedback,
            "reviewedBy": Auth.auth().currentUser?.uid ?? "",
            "reviewedByName": admin,
            "reviewedAt": FieldValue.serverTimestamp()
        ])
    }

    // Same fields the role requests screen writes, plus a readable summary.
    private func record(admin: String, action: String, summary: String,
                        target: String, reason: String) async throws {
        try await db.collection("auditLog").addDocument(data: [
            "actorId": Auth.auth().currentUser?.uid ?? "",
            "actorName": admin,
            "action": action,
            "summary": summary,
            "targetRef": target,
            "reason": reason,
            "createdAt": FieldValue.serverTimestamp()
        ])
    }

    private func count(_ query: Query) async -> Int {
        let result = try? await query.count.getAggregation(source: .server)
        return result?.count.intValue ?? 0
    }

    // Older entries only have an action code.
    private static func describe(_ action: String?) -> String {
        switch action {
        case "approveRole": "Approved a role request"
        case "declineRole": "Declined a role request"
        case "approveQuestion": "Approved a question"
        case "rejectQuestion": "Returned a question"
        default: "Admin action"
        }
    }

    // MARK: Firestore mapping

    private static func decode(_ data: [String: Any], id: String, quizId: String,
                               quiz: [String: Any]) -> ReviewQuestion? {
        guard let text = data["text"] as? String,
              let options = data["options"] as? [String], options.count == 4,
              let correctIndex = data["correctIndex"] as? Int else { return nil }
        let category = (quiz["category"] as? String).flatMap(CategoryToken.init) ?? .general
        var media: QuestionMedia?
        if let saved = data["media"] as? [String: Any],
           let kind = (saved["type"] as? String).flatMap(MediaKind.init) {
            media = QuestionMedia(kind: kind, altText: saved["altText"] as? String ?? "",
                                  url: saved["url"] as? String ?? "")
        }
        return ReviewQuestion(
            id: id,
            quizTitle: quiz["title"] as? String ?? "Quiz",
            creatorName: quiz["creatorName"] as? String ?? "Creator",
            category: category,
            difficulty: (data["difficulty"] as? String).flatMap(Difficulty.init) ?? .medium,
            source: (data["source"] as? String).flatMap(QuestionSource.init) ?? .creator,
            text: text,
            options: options,
            correctIndex: correctIndex,
            explanation: data["explanation"] as? String ?? "",
            status: (data["reviewStatus"] as? String).flatMap(ReviewStatus.init) ?? .pending,
            feedback: data["reviewFeedback"] as? String ?? "",
            quizId: quizId,
            creatorId: quiz["creatorId"] as? String ?? "",
            media: media
        )
    }

    static func encode(_ question: ReviewQuestion) -> [String: Any] {
        [
            "text": question.text,
            "options": question.options,
            "correctIndex": question.correctIndex,
            "explanation": question.explanation,
            "difficulty": question.difficulty.rawValue,
            "source": question.source.rawValue,
            "reviewStatus": question.status.rawValue,
            "reviewFeedback": question.feedback
        ]
    }
}
