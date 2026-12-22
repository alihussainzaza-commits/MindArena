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
        // Two players can take the last place at the same moment. The later one gives it back.
        let places = try await registrationsRef(tournament.id).order(by: "registeredAt").getDocuments().documents
        if let place = places.firstIndex(where: { $0.documentID == uid }), place >= tournament.maxPlayers {
            try await registrationsRef(tournament.id).document(uid).delete()
            throw RoomJoinError.full
        }
        var updated = tournament
        updated.isRegistered = true
        updated.isCheckedIn = false
        updated.registeredCount = places.count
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

    // Tells the host this player is here. Without it they get a no-show loss.
    func checkIn(to tournament: Tournament) async throws -> Tournament {
        guard isFirebaseReady else { return try await sample.checkIn(to: tournament) }
        guard let uid else { throw RoomJoinError.notFound }
        try await registrationsRef(tournament.id).document(uid).updateData(["checkedIn": true])
        var updated = tournament
        updated.isCheckedIn = true
        return updated
    }

    func refresh(_ tournament: Tournament) async -> Tournament {
        guard isFirebaseReady else { return await sample.refresh(tournament) }
        guard let document = try? await events.document(tournament.id).getDocument(),
              let latest = try? await load(document) else { return tournament }
        return latest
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
        tournament.quizId = quiz.id
        var data = Self.encode(tournament)
        data["quizId"] = quiz.id
        data["createdAt"] = FieldValue.serverTimestamp()
        try await ref.setData(data)
        return tournament
    }

    func update(_ tournament: Tournament, with settings: TournamentSettings) async throws -> Tournament {
        guard isFirebaseReady else { return try await sample.update(tournament, with: settings) }
        // The screen can be older than the event, so check it hasn't started since.
        guard let latest = try await load(try await events.document(tournament.id).getDocument()) else {
            throw TournamentError.notFound
        }
        guard latest.canEdit else { throw TournamentError.alreadyStarted }
        guard settings.playerLimit >= latest.registeredCount else { throw TournamentError.tooManyPlayers }
        var updated = latest
        updated.apply(settings)
        var data = Self.encode(updated)
        // Saving the form never changes where the event is up to.
        data["status"] = nil
        if let quiz = settings.quiz {
            updated.quizId = quiz.id
            data["quizId"] = quiz.id
        }
        try await events.document(tournament.id).setData(data, merge: true)
        return updated
    }

    func cancel(_ tournament: Tournament, reason: CancelReason) async {
        guard isFirebaseReady else { return }
        try? await events.document(tournament.id).updateData([
            "status": TournamentStatus.cancelled.rawValue,
            "cancelReason": reason.rawValue
        ])
        await NotificationSender.send(toAll: await registrations(for: tournament).map(\.id), icon: "xmark.circle",
                                      title: "\(tournament.name) was cancelled",
                                      body: "Reason: \(reason.rawValue). Your place has been released.")
    }

    // MARK: Bracket and rounds

    // The saved bracket once the host has started. Before that it's a preview
    // of round 1 from the registrations in sign-up order.
    func bracket(for tournament: Tournament) async -> [BracketMatch] {
        guard isFirebaseReady else { return await sample.bracket(for: tournament) }
        let saved = await loadMatches(tournament.id)
        if !saved.isEmpty { return saved }
        return BracketBuilder.firstRound(await entrants(for: tournament))
    }

    // Rounds the player has won are complete, the round of their next match is up next.
    func progression(for tournament: Tournament) async -> [TournamentRoundStep] {
        guard isFirebaseReady else { return await sample.progression(for: tournament) }
        let matches = await loadMatches(tournament.id)
        let total = max(matches.map(\.round).max() ?? BracketBuilder.rounds(for: tournament.maxPlayers), 1)
        let mine = matches.filter { $0.playerAId == uid || $0.playerBId == uid }
        return (1...total).map { round in
            let name = BracketBuilder.roundName(round, of: total)
            if let match = mine.first(where: { $0.round == round }) {
                if match.isDecided {
                    let won = match.winnerId == uid
                    return TournamentRoundStep(id: round, name: name, stage: .complete,
                                               detail: match.isBye ? "Bye · you advance" : (won ? "Won" : "Knocked out"))
                }
                let opponent = match.playerAId == uid ? match.playerB : match.playerA
                return TournamentRoundStep(id: round, name: name, stage: .upNext,
                                           detail: "vs \(opponent ?? "winner of the last round") · join when the host opens the room")
            }
            if round == 1 && matches.isEmpty {
                return TournamentRoundStep(id: round, name: name, stage: .upNext,
                                           detail: "Starts \(tournament.scheduleText). Check in before your match.")
            }
            return TournamentRoundStep(id: round, name: name, stage: .locked, detail: "Winners advance")
        }
    }

    // MARK: Running the rounds

    // Saves round 1 and marks the event live.
    func start(_ tournament: Tournament) async -> [BracketMatch] {
        guard isFirebaseReady else { return await sample.start(tournament) }
        let players = await entrants(for: tournament)
        let matches = BracketBuilder.firstRound(players)
        guard !matches.isEmpty else { return [] }
        await save(matches, in: tournament.id)
        try? await events.document(tournament.id).updateData(["status": TournamentStatus.live.rawValue])
        await NotificationSender.send(toAll: players.map(\.id), icon: "trophy",
                                      title: "\(tournament.name) has started",
                                      body: "Check in on the tournament page now or you get a no-show loss.")
        return matches
    }

    // A private 2-player room using the event's quiz and timer.
    func openRoom(for match: BracketMatch, in tournament: Tournament) async throws -> GameRoom {
        guard isFirebaseReady else { return try await sample.openRoom(for: match, in: tournament) }
        let quiz = QuizSummary(id: tournament.quizId, title: tournament.quizTitle, category: tournament.category,
                               difficulty: .medium, questionCount: tournament.questionsPerRound,
                               timePerQuestion: tournament.timerSeconds, creatorName: "", plays: 0)
        var settings = RoomSettings()
        settings.name = String("\(match.playerA ?? "") vs \(match.playerB ?? "")".prefix(30))
        settings.quiz = quiz
        settings.playerLimit = 2
        settings.visibility = .private
        settings.timerSeconds = tournament.timerSeconds
        settings.shuffleAnswers = tournament.shuffleAnswers
        var room = try await FirestoreRoomService().createRoom(settings, hostName: tournament.hostName)
        // Lets the players' phones save this match as a tournament game.
        try await db.collection("rooms").document(room.id).updateData(["tournamentId": tournament.id])
        room.tournamentId = tournament.id
        try await matchesRef(tournament.id).document(match.id)
            .updateData(["roomId": room.id, "roomCode": room.code])
        await NotificationSender.send(toAll: [match.playerAId, match.playerBId].compactMap { $0 }, icon: "play.circle",
                                      title: "Your match room is open",
                                      body: "\(tournament.name): \(match.playerA ?? "") vs \(match.playerB ?? ""). Join from the tournament page.")
        return room
    }

    // Picks the winner from the room scores (ties go to the faster player), moves
    // them on and closes the room. The final crowns the champion.
    func finish(_ match: BracketMatch, in tournament: Tournament) async -> [BracketMatch] {
        guard isFirebaseReady else { return await sample.finish(match, in: tournament) }
        var matches = await loadMatches(tournament.id)
        guard let index = matches.firstIndex(where: { $0.id == match.id }),
              !matches[index].isDecided,
              let roomId = matches[index].roomId else { return matches }
        let roomRef = db.collection("rooms").document(roomId)
        let players = (try? await roomRef.collection("players").getDocuments())?.documents ?? []
        let answers = (try? await roomRef.collection("answers").getDocuments())?.documents ?? []

        // If the match never started, only a player who came to the room can win it.
        let hasPlayed = (try? await roomRef.getDocument())?.data()?["status"] as? String != RoomStatus.lobby.rawValue
        let aIsHere = players.contains { $0.documentID == matches[index].playerAId }
        let bIsHere = players.contains { $0.documentID == matches[index].playerBId }
        if !hasPlayed && aIsHere == bIsHere { return matches }

        func score(_ id: String?) -> Int {
            players.first { $0.documentID == id }?.data()["score"] as? Int ?? 0
        }
        // A player who never joined gets the slowest possible time.
        func time(_ id: String?) -> Double {
            guard players.contains(where: { $0.documentID == id }) else { return .infinity }
            let times = answers.filter { $0.data()["uid"] as? String == id }
                .map { Double($0.data()["timeTakenMs"] as? Int ?? 0) / 1000 }
            return BracketBuilder.totalTime(answers: times, questions: tournament.questionsPerRound,
                                            timer: tournament.timerSeconds)
        }
        let current = matches[index]
        // Someone who left or didn't reconnect in 45 s loses, even with more points.
        func isGone(_ id: String?) -> Bool {
            let status = players.first { $0.documentID == id }?.data()["status"] as? String
            return status == PlayerConnection.left.rawValue || status == PlayerConnection.removed.rawValue
        }
        let aIsGone = isGone(current.playerAId)
        let bIsGone = isGone(current.playerBId)
        if aIsGone != bIsGone {
            matches[index].decide(aIsGone ? .b : .a)
        } else {
            matches[index].decide(BracketBuilder.winner(scoreA: score(current.playerAId), scoreB: score(current.playerBId),
                                                        timeA: time(current.playerAId), timeB: time(current.playerBId)))
        }
        matches = await saveResult(matches, in: tournament)
        try? await roomRef.updateData(["status": RoomStatus.ended.rawValue])
        return matches
    }

    // Uses the newest check-ins, in case the player arrived a moment ago.
    func giveNoShow(_ match: BracketMatch, in tournament: Tournament) async -> [BracketMatch] {
        guard isFirebaseReady else { return await sample.giveNoShow(match, in: tournament) }
        var matches = await loadMatches(tournament.id)
        guard let index = matches.firstIndex(where: { $0.id == match.id }),
              matches[index].isReady, !matches[index].isDecided,
              let snapshot = try? await registrationsRef(tournament.id).getDocuments() else { return matches }
        let here = Set(snapshot.documents.filter { $0.data()["checkedIn"] as? Bool == true }.map(\.documentID))
        let current = matches[index]
        guard let winner = BracketBuilder.walkover(aIsHere: here.contains(current.playerAId ?? ""),
                                                   bIsHere: here.contains(current.playerBId ?? "")) else { return matches }
        matches[index].decide(winner)
        let missing = [current.playerAId, current.playerBId].compactMap { $0 }.filter { !here.contains($0) }
        await NotificationSender.send(toAll: missing, icon: "person.slash", title: "No-show in \(tournament.name)",
                                      body: "You didn't check in for your match, so you're out of the tournament.")
        return await saveResult(matches, in: tournament)
    }

    // Moves the winners on and saves the bracket. The final crowns the champion.
    private func saveResult(_ decided: [BracketMatch], in tournament: Tournament) async -> [BracketMatch] {
        let matches = BracketBuilder.advance(decided)
        await save(matches, in: tournament.id)
        guard BracketBuilder.isOver(matches) else { return matches }

        if let champion = BracketBuilder.champion(matches) {
            // The champion's own phone picks up the reward using championId.
            let lastRound = matches.map(\.round).max()
            let championId = matches.first { $0.round == lastRound }?.winnerId
            try? await events.document(tournament.id).updateData([
                "status": TournamentStatus.completed.rawValue,
                "champion": champion,
                "championId": championId ?? ""
            ])
            await NotificationSender.send(to: championId ?? "", icon: "crown.fill",
                                          title: "You won \(tournament.name)!",
                                          body: "Open Progress to collect your \(XPEngine.championBonus) XP and Campus Champion badge.")
        } else {
            // Nobody turned up for the final.
            try? await events.document(tournament.id).updateData(["status": TournamentStatus.completed.rawValue])
        }
        return matches
    }

    func myMatch(in tournament: Tournament) async -> BracketMatch? {
        guard isFirebaseReady, let uid else { return await sample.myMatch(in: tournament) }
        return await loadMatches(tournament.id).first {
            ($0.playerAId == uid || $0.playerBId == uid) && !$0.isDecided && $0.roomCode != nil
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

    private func matchesRef(_ id: String) -> CollectionReference {
        events.document(id).collection("matches")
    }

    private func entrants(for tournament: Tournament) async -> [BracketBuilder.Entrant] {
        await registrations(for: tournament).map { .init(id: $0.id, name: $0.name) }
    }

    private func loadMatches(_ id: String) async -> [BracketMatch] {
        let snapshot = try? await matchesRef(id).getDocuments()
        return (snapshot?.documents ?? []).compactMap { document in
            let data = document.data()
            guard let round = data["round"] as? Int else { return nil }
            return BracketMatch(id: document.documentID, round: round,
                                playerA: data["playerA"] as? String, playerB: data["playerB"] as? String,
                                winner: data["winner"] as? String, isBye: data["isBye"] as? Bool ?? false,
                                playerAId: data["playerAId"] as? String, playerBId: data["playerBId"] as? String,
                                savedSide: (data["winnerSide"] as? String).flatMap(MatchSide.init),
                                roomId: data["roomId"] as? String, roomCode: data["roomCode"] as? String)
        }
        .sorted { ($0.round, $0.slot) < ($1.round, $1.slot) }
    }

    // Empty values are left out, Firestore can't store nil.
    private func save(_ matches: [BracketMatch], in id: String) async {
        let batch = db.batch()
        for match in matches {
            var data: [String: Any] = ["round": match.round, "slot": match.slot, "isBye": match.isBye]
            let optional: [String: String?] = [
                "playerA": match.playerA, "playerB": match.playerB, "winner": match.winner,
                "winnerSide": match.savedSide?.rawValue,
                "playerAId": match.playerAId, "playerBId": match.playerBId,
                "roomId": match.roomId, "roomCode": match.roomCode
            ]
            for (key, value) in optional {
                if let value { data[key] = value }
            }
            batch.setData(data, forDocument: matchesRef(id).document(match.id), merge: true)
        }
        try? await batch.commit()
    }

    private func registrationCount(_ id: String) async throws -> Int {
        let result = try await registrationsRef(id).count.getAggregation(source: .server)
        return result.count.intValue
    }

    // Adds the live count and whether the signed-in user has a place.
    private func load(_ document: DocumentSnapshot) async throws -> Tournament? {
        guard let data = document.data(), var tournament = Self.decode(data, id: document.documentID) else { return nil }
        tournament.registeredCount = try await registrationCount(document.documentID)
        if let uid {
            let place = try await registrationsRef(document.documentID).document(uid).getDocument()
            tournament.isRegistered = place.exists
            tournament.isCheckedIn = place.data()?["checkedIn"] as? Bool ?? false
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
            hostId: data["hostId"] as? String ?? "",
            quizId: data["quizId"] as? String ?? ""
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
