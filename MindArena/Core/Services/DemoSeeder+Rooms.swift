//
//  DemoSeeder+Rooms.swift
//  MindArena
//
//  Created by Ali Hussain on 12/12/2026.
//

import Foundation
import FirebaseFirestore

// Demo tournaments for the debug "Seed demo data" button, and the clean-up of test data.
// Fixed ids mean running it again just overwrites the same docs.
extension DemoSeeder {
    // Rooms aren't seeded any more: a room without a real host can't be played.
    static func seedTournaments() async throws {
        let db = Firestore.firestore()
        // The demo host and player are real accounts, so look up their uids.
        let mayaID = try await uid(forEmail: SeedData.challengeHost.email, in: db) ?? "demo-host"
        let alexID = try await uid(forEmail: SeedData.player.email, in: db)

        let batch = db.batch()
        for seed in SeedData.tournaments {
            var tournament = seed
            tournament.hostId = mayaID
            let mix = QuizSummary.randomMix(tournament.category, count: tournament.questionsPerRound)
            tournament.quizId = mix.id
            tournament.quizTitle = mix.title
            var data = FirestoreTournamentService.encode(tournament)
            data["quizId"] = mix.id
            data["questions"] = QuestionPoolService.encode(
                await QuestionPoolService.draw(tournament.questionsPerRound * tournament.rounds, in: tournament.category))
            data["createdAt"] = FieldValue.serverTimestamp()
            let ref = db.collection("tournaments").document(tournament.id)
            batch.setData(data, forDocument: ref)
            // Only real accounts can play, so Alex is the only one registered.
            if tournament.isRegistered, let alexID {
                batch.setData(["displayName": SeedData.player.displayName, "registeredAt": FieldValue.serverTimestamp()],
                              forDocument: ref.collection("registrations").document(alexID))
            }
        }
        try await batch.commit()
    }

    // MARK: Clean up

    // Deletes test data: old rooms, quizzes and tournaments called "test…", drafts
    // without a title, and made-up players in the demo tournaments.
    // Returns what it deleted. With dryRun it only makes the list.
    static func cleanUp(dryRun: Bool = false) async throws -> [String] {
        let db = Firestore.firestore()
        var deleted: [String] = []

        func delete(_ document: QueryDocumentSnapshot, _ label: String, collections: [String]) async throws {
            if !dryRun {
                for name in collections {
                    for child in try await document.reference.collection(name).getDocuments().documents {
                        try await child.reference.delete()
                    }
                }
                try await document.reference.delete()
            }
            deleted.append(label)
        }

        for room in try await db.collection("rooms").getDocuments().documents {
            let created = (room.data()["createdAt"] as? Timestamp)?.dateValue() ?? .distantPast
            guard Date.now.timeIntervalSince(created) > 6 * 3600 || isTest(room.data()["name"] as? String ?? "") else { continue }
            try await delete(room, "Room \(room.data()["name"] as? String ?? room.documentID)", collections: ["players", "answers"])
        }
        for quiz in try await db.collection("quizzes").getDocuments().documents {
            let title = (quiz.data()["title"] as? String ?? "").trimmed
            guard title.isEmpty || isTest(title) else { continue }
            try await delete(quiz, "Quiz \(title.isEmpty ? "without a title" : title)", collections: ["questions"])
        }
        for event in try await db.collection("tournaments").getDocuments().documents {
            let name = event.data()["name"] as? String ?? ""
            if isTest(name) || name == "Auto Cup" {
                if !dryRun {
                    for play in try await db.collection("tournamentPlays")
                        .whereField("tournamentId", isEqualTo: event.documentID).getDocuments().documents {
                        try? await play.reference.delete()
                    }
                }
                try await delete(event, "Tournament \(name)", collections: ["registrations", "matches"])
                continue
            }
            guard event.data()["status"] as? String != TournamentStatus.completed.rawValue else { continue }
            // Made-up players have an id like "sam-patel", real ones have a Firebase uid.
            for player in try await event.reference.collection("registrations").getDocuments().documents
            where madeUpPlayers.contains(player.documentID) {
                if !dryRun { try await player.reference.delete() }
                deleted.append("Player \(player.documentID) in \(name)")
            }
        }
        return deleted
    }

    static func isTest(_ name: String) -> Bool { name.trimmed.lowercased().hasPrefix("test") }

    private static let madeUpPlayers: Set<String> = [
        "sam-patel", "jo-chen", "lee-kim", "mia-torres", "noah-ali", "ava-reed", "omar-haddad", "lina-saleh",
        "zara-khan", "ethan-brooks", "sara-ahmed", "leo-martins", "hana-yusuf", "ryan-cole", "maryam-ali", "kai-nguyen",
        "nora-hassan", "adam-fox", "layla-aziz", "ben-carter", "iris-wong", "yusuf-karim", "ella-price", "tariq-nasser"
    ]

    private static func uid(forEmail email: String, in db: Firestore) async throws -> String? {
        let snapshot = try await db.collection("users")
            .whereField("email", isEqualTo: email)
            .limit(to: 1)
            .getDocuments()
        return snapshot.documents.first?.documentID
    }
}
