//
//  DemoSeeder+Rooms.swift
//  MindArena
//
//  Created by Ali Hussain on 12/12/2026.
//

import Foundation
import FirebaseFirestore

// Demo rooms and tournaments for the debug "Seed demo data" button.
// Fixed ids mean running it again just overwrites the same docs.
extension DemoSeeder {
    // Names used to fill the tournament registrations.
    private static let entrantNames = [
        "Sam Patel", "Jo Chen", "Lee Kim", "Mia Torres", "Noah Ali", "Ava Reed",
        "Omar Haddad", "Lina Saleh", "Zara Khan", "Ethan Brooks", "Sara Ahmed", "Leo Martins",
        "Hana Yusuf", "Ryan Cole", "Maryam Ali", "Kai Nguyen", "Nora Hassan", "Adam Fox",
        "Layla Aziz", "Ben Carter", "Iris Wong", "Yusuf Karim", "Ella Price", "Tariq Nasser"
    ]

    static func seedRoomsAndTournaments() async throws {
        let db = Firestore.firestore()
        // The demo host and player are real accounts, so look up their uids.
        let mayaID = try await uid(forEmail: SeedData.challengeHost.email, in: db) ?? "demo-host"
        let alexID = try await uid(forEmail: SeedData.player.email, in: db)

        let batch = db.batch()

        // MIND42 with three regulars already waiting and ready.
        for seed in SeedData.rooms where seed.visibility == .public {
            var room = seed
            room.hostId = mayaID
            let roomRef = db.collection("rooms").document(room.id)
            var data = FirestoreRoomService.encode(room)
            data["createdAt"] = FieldValue.serverTimestamp()
            batch.setData(data, forDocument: roomRef)
            for (index, player) in room.players.enumerated() {
                batch.setData([
                    "nickname": player.nickname,
                    "level": player.level,
                    "isReady": player.isReady,
                    "score": 0,
                    "correctCount": 0,
                    "status": PlayerConnection.connected.rawValue,
                    "joinedAt": Timestamp(date: Date.now.addingTimeInterval(Double(index)))
                ], forDocument: roomRef.collection("players").document(player.id))
            }
        }

        // Campus Cup, Word Masters, Brain Bowl and a finished one for the Completed tab.
        for seed in SeedData.tournaments {
            var tournament = seed
            tournament.hostId = mayaID
            let eventRef = db.collection("tournaments").document(tournament.id)
            var data = FirestoreTournamentService.encode(tournament)
            data["createdAt"] = FieldValue.serverTimestamp()
            batch.setData(data, forDocument: eventRef)

            var names = Array(entrantNames.prefix(tournament.registeredCount))
            if tournament.isRegistered, let alexID, !names.isEmpty {
                names.removeLast()
                batch.setData(registration(SeedData.player.displayName, checkedIn: true, order: 0),
                              forDocument: eventRef.collection("registrations").document(alexID))
            }
            for (index, name) in names.enumerated() {
                let id = name.lowercased().replacingOccurrences(of: " ", with: "-")
                batch.setData(registration(name, checkedIn: index < 3, order: index + 1),
                              forDocument: eventRef.collection("registrations").document(id))
            }
        }
        try await batch.commit()
    }

    private static func registration(_ name: String, checkedIn: Bool, order: Int) -> [String: Any] {
        [
            "displayName": name,
            "registeredAt": Timestamp(date: Date.now.addingTimeInterval(Double(order))),
            "checkedIn": checkedIn
        ]
    }

    private static func uid(forEmail email: String, in db: Firestore) async throws -> String? {
        let snapshot = try await db.collection("users")
            .whereField("email", isEqualTo: email)
            .limit(to: 1)
            .getDocuments()
        return snapshot.documents.first?.documentID
    }
}
