//
//  FirestoreTournamentService.swift
//  MindArena
//
//  Created by Ali Hussain on 12/12/2026.
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

// Tournaments saved in Firestore as tournaments/{id}. A player's place is
// tournaments/{id}/registrations/{uid}, so the count is just the number of docs.
struct FirestoreTournamentService: TournamentServiceProtocol {
    private let sample = MockTournamentService()

    // Previews have Firebase set up but nobody signed in, so they use samples.
    private var isFirebaseReady: Bool { FirebaseApp.app() != nil && Auth.auth().currentUser != nil }
    private var db: Firestore { Firestore.firestore() }
    private var events: CollectionReference { db.collection("tournaments") }
    private var uid: String? { Auth.auth().currentUser?.uid }

    // MARK: Listing

    // Public events plus any private ones the user hosts or is registered for.
    func tournaments() async -> [Tournament] {
        guard isFirebaseReady else { return await sample.tournaments() }
        do {
            let snapshot = try await events.order(by: "startAt").getDocuments()
            var found: [Tournament] = []
            for document in snapshot.documents {
                guard let tournament = try await load(document) else { continue }
                if tournament.visibility == .public || tournament.isRegistered || tournament.hostId == uid {
                    found.append(tournament)
                }
            }
            return found
        } catch {
            return []
        }
    }

    func hostedTournaments() async -> [Tournament] {
        guard isFirebaseReady, let uid else { return await sample.hostedTournaments() }
        do {
            let snapshot = try await events.whereField("hostId", isEqualTo: uid).getDocuments()
            var found: [Tournament] = []
            for document in snapshot.documents {
                if let tournament = try await load(document) { found.append(tournament) }
            }
            return found.sorted { $0.startAt < $1.startAt }
        } catch {
            return []
        }
    }

    func registrations(for tournament: Tournament) async -> [TournamentRegistration] {
        guard isFirebaseReady else { return await sample.registrations(for: tournament) }
        let snapshot = try? await registrationsRef(tournament.id).order(by: "registeredAt").getDocuments()
        return (snapshot?.documents ?? []).map { document in
            let data = document.data()
            return TournamentRegistration(id: document.documentID,
                                          name: data["displayName"] as? String ?? "Player",
                                          checkedIn: data["checkedIn"] as? Bool ?? false)
        }
    }

    // MARK: Player actions

    func register(for tournament: Tournament) async throws -> Tournament {
        guard isFirebaseReady else { return try await sample.register(for: tournament) }
        guard let uid else { throw RoomJoinError.notFound }
        let count = try await registrationCount(tournament.id)
        guard count < tournament.maxPlayers else { throw RoomJoinError.full }

        // Copy the name in so the host's list doesn't need extra reads.
        let profile = try await db.collection("users").document(uid).getDocument().data()
        try await registrationsRef(tournament.id).document(uid).setData([
            "displayName": profile?["displayName"] as? String ?? "Player",
            "registeredAt": FieldValue.serverTimestamp(),
            "checkedIn": false
        ])
        var updated = tournament
        updated.isRegistered = true
        updated.registeredCount = count + 1
        return updated
    }

    // Withdrawing before check-in frees the place.
    func withdraw(from tournament: Tournament) async throws -> Tournament {
        guard isFirebaseReady else { return try await sample.withdraw(from: tournament) }
        guard let uid else { throw RoomJoinError.notFound }
        try await registrationsRef(tournament.id).document(uid).delete()
        var updated = tournament
        updated.isRegistered = false
        updated.registeredCount = try await registrationCount(tournament.id)
        return updated
    }

    // MARK: Host actions

    func publish(_ settings: TournamentSettings, hostName: String) async throws -> Tournament {
        guard isFirebaseReady else { return try await sample.publish(settings, hostName: hostName) }
        guard let quiz = settings.quiz, let uid else { throw RoomJoinError.notFound }
        let ref = events.document()
        var tournament = Tournament(id: ref.documentID, name: "", hostName: hostName,
                                    quizTitle: quiz.title, category: quiz.category,
                                    maxPlayers: settings.playerLimit, registeredCount: 0,
                                    startAt: settings.startAt, hostId: uid)
        tournament.apply(settings)
        var data = Self.encode(tournament)
        data["quizId"] = quiz.id
        data["createdAt"] = FieldValue.serverTimestamp()
        try await ref.setData(data)
        return tournament
    }

    func update(_ tournament: Tournament, with settings: TournamentSettings) async throws -> Tournament {
        guard isFirebaseReady else { return try await sample.update(tournament, with: settings) }
        var updated = tournament
        updated.apply(settings)
        var data = Self.encode(updated)
        if let quiz = settings.quiz { data["quizId"] = quiz.id }
        try await events.document(tournament.id).setData(data, merge: true)
        return updated
    }

    // Registered players are told through notifications in a later phase.
    func cancel(_ tournament: Tournament, reason: CancelReason) async {
        guard isFirebaseReady else { return }
        try? await events.document(tournament.id).updateData([
            "status": TournamentStatus.cancelled.rawValue,
            "cancelReason": reason.rawValue
        ])
    }

    // MARK: Bracket and rounds

    // Round 1 is built from the registrations in sign-up order. Byes fill the
    // empty slots and later rounds wait for winners.
    func bracket(for tournament: Tournament) async -> [BracketMatch] {
        guard isFirebaseReady else { return await sample.bracket(for: tournament) }
        let names = await registrations(for: tournament).map(\.name)
        guard names.count >= 2 else { return [] }

        let totalRounds = BracketBuilder.rounds(for: names.count)
        let slots = 1 << totalRounds
        let padded = names + Array(repeating: "Bye", count: slots - names.count)
        var matches: [BracketMatch] = []
        for index in 0..<(slots / 2) {
            let playerA = padded[index]
            // Pair the top half with the bottom half so byes are spread out.
            let playerB = padded[slots - 1 - index]
            let isBye = playerB == "Bye"
            matches.append(BracketMatch(id: "r1-\(index + 1)", round: 1, playerA: playerA,
                                        playerB: playerB, winner: isBye ? playerA : nil, isBye: isBye))
        }
        if totalRounds > 1 {
            for round in 2...totalRounds {
                for index in 0..<(slots >> round) {
                    matches.append(BracketMatch(id: "r\(round)-\(index + 1)", round: round,
                                                playerA: nil, playerB: nil))
                }
            }
        }
        return matches
    }

    func progression(for tournament: Tournament) async -> [TournamentRoundStep] {
        guard isFirebaseReady else { return await sample.progression(for: tournament) }
        let total = max(BracketBuilder.rounds(for: tournament.maxPlayers), 1)
        return (1...total).map { round in
            let name = BracketBuilder.roundName(round, of: total)
            if round == 1 {
                return TournamentRoundStep(id: round, name: name, stage: .upNext,
                                           detail: "Starts \(tournament.scheduleText). Check in before your match.")
            }
            return TournamentRoundStep(id: round, name: name, stage: .locked, detail: "Winners advance")
        }
    }

    // Creators offer quizzes with the quiz creator work, so these are still samples.
    func submissions(for tournament: Tournament) async -> [QuizSubmission] {
        await sample.submissions(for: tournament)
    }

    // MARK: Helpers

    private func registrationsRef(_ id: String) -> CollectionReference {
        events.document(id).collection("registrations")
    }

    private func registrationCount(_ id: String) async throws -> Int {
        let result = try await registrationsRef(id).count.getAggregation(source: .server)
        return result.count.intValue
    }

    // Adds the live count and whether the signed-in user has a place.
    private func load(_ document: QueryDocumentSnapshot) async throws -> Tournament? {
        guard var tournament = Self.decode(document.data(), id: document.documentID) else { return nil }
        tournament.registeredCount = try await registrationCount(document.documentID)
        if let uid {
            tournament.isRegistered = try await registrationsRef(document.documentID)
                .document(uid).getDocument().exists
        }
        return tournament
    }

    // MARK: Firestore mapping

    static func decode(_ data: [String: Any], id: String) -> Tournament? {
        guard let name = data["name"] as? String,
              let category = (data["category"] as? String).flatMap(CategoryToken.init),
              let startAt = (data["startAt"] as? Timestamp)?.dateValue() else { return nil }
        return Tournament(
            id: id, name: name,
            hostName: data["hostName"] as? String ?? "Host",
            quizTitle: data["quizTitle"] as? String ?? name,
            category: category,
            maxPlayers: data["maxPlayers"] as? Int ?? 32,
            registeredCount: 0,
            timerSeconds: data["timerSeconds"] as? Int ?? 20,
            questionsPerRound: data["questionsPerRound"] as? Int ?? 10,
            startAt: startAt,
            visibility: (data["visibility"] as? String).flatMap(RoomVisibility.init) ?? .public,
            status: (data["status"] as? String).flatMap(TournamentStatus.init) ?? .registrationOpen,
            shuffleAnswers: data["shuffleAnswers"] as? Bool ?? false,
            allowSpectators: data["allowSpectators"] as? Bool ?? false,
            rewardXP: data["rewardXP"] as? Int ?? 500,
            rewardBadge: data["rewardBadge"] as? String ?? "Campus Champion",
            hostId: data["hostId"] as? String ?? ""
        )
    }

    static func encode(_ tournament: Tournament) -> [String: Any] {
        [
            "name": tournament.name,
            "hostId": tournament.hostId,
            "hostName": tournament.hostName,
            "quizTitle": tournament.quizTitle,
            "category": tournament.category.rawValue,
            "maxPlayers": tournament.maxPlayers,
            "format": "knockout",
            "rounds": tournament.rounds,
            "timerSeconds": tournament.timerSeconds,
            "questionsPerRound": tournament.questionsPerRound,
            "startAt": Timestamp(date: tournament.startAt),
            "visibility": tournament.visibility.rawValue,
            "status": tournament.status.rawValue,
            "shuffleAnswers": tournament.shuffleAnswers,
            "allowSpectators": tournament.allowSpectators,
            "rewardXP": tournament.rewardXP,
            "rewardBadge": tournament.rewardBadge
        ]
    }
}
