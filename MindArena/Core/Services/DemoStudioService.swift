//
//  DemoStudioService.swift
//  MindArena
//

import Foundation
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore

// What the admin's Demo mode screen reads and changes.
struct DemoStudioService {
    private var db: Firestore { Firestore.firestore() }
    private var isReady: Bool { FirebaseApp.app() != nil && Auth.auth().currentUser != nil }

    // Every room still waiting for players, public and private.
    func rooms() async throws -> [GameRoom] {
        guard isReady else { return SeedData.rooms.filter { $0.status == .lobby } }
        let service = FirestoreRoomService()
        var found: [GameRoom] = []
        for document in try await db.collection("rooms")
            .whereField("status", isEqualTo: RoomStatus.lobby.rawValue).getDocuments().documents {
            // Older than 6 hours means the host forgot about it.
            let created = (document.data()["createdAt"] as? Timestamp)?.dateValue() ?? .now
            guard Date.now.timeIntervalSince(created) < 6 * 3600,
                  let room = await service.room(withID: document.documentID) else { continue }
            found.append(room)
        }
        return found.sorted { $0.name < $1.name }
    }

    // Tournaments that haven't started yet.
    func tournaments() async throws -> [Tournament] {
        guard isReady else { return SeedData.tournaments.filter(\.canEdit) }
        let service = FirestoreTournamentService()
        var found: [Tournament] = []
        for document in try await db.collection("tournaments")
            .whereField("startAt", isGreaterThan: Timestamp(date: ServerClock.now))
            .order(by: "startAt").getDocuments().documents {
            guard var event = FirestoreTournamentService.decode(document.data(), id: document.documentID),
                  event.canEdit else { continue }
            event.registeredCount = await service.registrations(for: event).filter { $0.removedAt == nil }.count
            found.append(event)
        }
        return found
    }

    // Real accounts that can play. The made-up leaderboard players have no email.
    func accounts() async throws -> [AppUser] {
        guard isReady else { return [SeedData.player, SeedData.quizCreator, SeedData.challengeHost] }
        let roles = [UserRole.player, .quizCreator, .challengeHost].map(\.rawValue)
        return try await db.collection("users").whereField("role", in: roles).limit(to: 200).getDocuments().documents
            .compactMap { document in
                let data = document.data()
                guard let name = data["displayName"] as? String, let email = data["email"] as? String, !email.isEmpty,
                      let role = (data["role"] as? String).flatMap(UserRole.init) else { return nil }
                let xp = data["totalXP"] as? Int ?? 0
                return AppUser(id: document.documentID, displayName: name, email: email, role: role,
                               level: LevelSystem.level(for: xp), totalXP: xp)
            }
            .sorted { $0.displayName.localizedCompare($1.displayName) == .orderedAscending }
    }

    // MARK: Getting an account ready

    // 1 XP short, so any game reaches the next level. nil at the top level.
    static func xpBeforeNextLevel(totalXP: Int) -> Int? {
        let missing = LevelSystem.xpToNextLevel(fromTotalXP: totalXP)
        return missing > 0 ? totalXP + missing - 1 : nil
    }

    func almostLevelUp(_ user: AppUser) async throws {
        guard isReady, let xp = Self.xpBeforeNextLevel(totalXP: user.totalXP) else { return }
        try await db.collection("users").document(user.id)
            .updateData(["totalXP": xp, "level": LevelSystem.level(for: xp)])
    }

    // Badges that normally need many games.
    static let slowBadges: [BadgeID] = [.quickThinker, .curiousMind, .tenWins, .onARoll, .wordWizard, .logicExpert]

    // One step before bronze. A badge that is further already stays as it is.
    func almostBadges(_ user: AppUser) async throws {
        guard isReady else { return }
        let userRef = db.collection("users").document(user.id)
        var counts: [String: Int] = [:]
        for document in try await userRef.collection("badges").getDocuments(source: .server).documents {
            counts[document.documentID] = document.data()["current"] as? Int ?? 0
        }
        let batch = db.batch()
        for badge in Self.slowBadges {
            let almost = BadgeEvaluator.target(for: badge) - 1
            guard (counts[badge.rawValue] ?? 0) < almost else { continue }
            batch.setData(["current": almost], forDocument: userRef.collection("badges").document(badge.rawValue), merge: true)
            // On a Roll counts wins in a row, which are saved apart.
            if badge == .onARoll {
                batch.setData(["winStreak": almost], forDocument: userRef.collection("progress").document("badgeState"), merge: true)
            }
        }
        try await batch.commit()
    }

    // MARK: Cleaning up

    // Takes the demo players out of everything that hasn't started. Returns how many.
    func removeDemoPlayers() async throws -> Int {
        guard isReady else { return 0 }
        var places: [DocumentReference] = []
        for room in try await db.collection("rooms")
            .whereField("status", isEqualTo: RoomStatus.lobby.rawValue).getDocuments().documents {
            places += try await room.reference.collection("players").getDocuments().documents.map(\.reference)
        }
        for event in try await db.collection("tournaments")
            .whereField("startAt", isGreaterThan: Timestamp(date: ServerClock.now)).getDocuments().documents {
            places += try await event.reference.collection("registrations").getDocuments().documents.map(\.reference)
        }
        let demo = places.filter { DemoPlayers.isDemo($0.documentID) }
        for start in stride(from: 0, to: demo.count, by: 400) {
            let batch = db.batch()
            for place in demo[start..<min(start + 400, demo.count)] { batch.deleteDocument(place) }
            try await batch.commit()
        }
        return demo.count
    }
}
