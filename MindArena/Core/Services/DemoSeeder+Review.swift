//
//  DemoSeeder+Review.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 12/12/2026.
//

import Foundation
import FirebaseFirestore

// Review queue, notifications and audit log for the debug "Seed demo data" button.
// Fixed ids mean running it again just overwrites the same docs.
extension DemoSeeder {
    static func seedReviewAndNotifications() async throws {
        let db = Firestore.firestore()
        let ninaID = try await userID(email: SeedData.quizCreator.email, in: db) ?? "demo-creator"
        var batch = db.batch()

        // Nina's quizzes and the questions waiting for review.
        let byQuiz = Dictionary(grouping: SeedData.reviewQueue, by: \.quizTitle)
        for (title, questions) in byQuiz {
            guard let first = questions.first else { continue }
            let quizID = title.lowercased().replacingOccurrences(of: " ", with: "-")
            let quizRef = db.collection("quizzes").document(quizID)
            batch.setData([
                "title": title,
                "category": first.category.rawValue,
                "difficulty": first.difficulty.rawValue,
                "creatorId": ninaID,
                "creatorName": first.creatorName,
                "status": quizStatus(for: questions),
                "questionCount": questions.count,
                "updatedAt": FieldValue.serverTimestamp()
            ], forDocument: quizRef, merge: true)
            for question in questions {
                batch.setData(FirestoreReviewService.encode(question),
                              forDocument: quizRef.collection("questions").document(question.id))
            }
        }

        try await commit(batch, part: "quizzes")
        batch = db.batch()

        // Each demo account gets the notifications for its role.
        for persona in SeedData.allPersonas {
            guard let uid = try await userID(email: persona.email, in: db) else { continue }
            let inbox = db.collection("users").document(uid).collection("notifications")
            for item in SeedData.notifications where item.role == persona.role {
                batch.setData([
                    "icon": item.icon,
                    "title": item.title,
                    "body": item.body,
                    "read": item.isRead,
                    "createdAt": Timestamp(date: item.date)
                ], forDocument: inbox.document("seed-\(item.id)"))
            }
        }

        try await commit(batch, part: "notifications")
        batch = db.batch()

        // Audit entries can't be changed, so only add the ones that aren't there yet.
        for entry in SeedData.auditLog {
            let entryRef = db.collection("auditLog").document("seed-\(entry.id)")
            guard try await !entryRef.getDocument().exists else { continue }
            batch.setData([
                "actorId": "",
                "actorName": entry.actor,
                "action": "seed",
                "summary": entry.action,
                "targetRef": "",
                "reason": entry.reason,
                "createdAt": Timestamp(date: entry.date)
            ], forDocument: entryRef)
        }
        try await commit(batch, part: "audit log")
    }

    // Says which part failed so seeding problems are easier to find.
    private static func commit(_ batch: WriteBatch, part: String) async throws {
        do {
            try await batch.commit()
        } catch {
            throw NSError(domain: "DemoSeeder", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "\(part): \(error.localizedDescription)"])
        }
    }

    // Published only when every question is approved, a rejection sends it back.
    private static func quizStatus(for questions: [ReviewQuestion]) -> String {
        if questions.allSatisfy({ $0.status == .approved }) { return "published" }
        if questions.contains(where: { $0.status == .rejected }) { return "draft" }
        return "inReview"
    }

    private static func userID(email: String, in db: Firestore) async throws -> String? {
        try await db.collection("users").whereField("email", isEqualTo: email)
            .limit(to: 1).getDocuments().documents.first?.documentID
    }
}
