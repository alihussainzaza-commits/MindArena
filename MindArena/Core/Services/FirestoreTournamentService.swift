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
// tournaments/{id}/registrations/{uid}. What they answer in each round is in
// tournamentPlays/{tournament_round_uid}, written only by that player.
struct FirestoreTournamentService: TournamentServiceProtocol {
    private let sample = MockTournamentService()

    // Previews have Firebase set up but nobody signed in, so they use samples.
    private var isFirebaseReady: Bool { FirebaseApp.app() != nil && Auth.auth().currentUser != nil }
    private var db: Firestore { Firestore.firestore() }
    private var events: CollectionReference { db.collection("tournaments") }
    private var plays: CollectionReference { db.collection("tournamentPlays") }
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
        let snapshot = try? await registrationsRef(tournament.id).getDocuments()
        return Self.decodePlayers(snapshot?.documents ?? [], startAt: tournament.startAt)
    }

    // MARK: Player actions

    func register(for tournament: Tournament) async throws -> Tournament {
        guard isFirebaseReady else { return try await sample.register(for: tournament) }
        guard let uid else { throw RoomJoinError.notFound }
        guard ServerClock.now < tournament.startAt else { throw TournamentError.alreadyStarted }
        let place = registrationsRef(tournament.id).document(uid)
        // A removed player keeps their old place, so they can't come back.
        guard try await !place.getDocument().exists else { throw TournamentError.removed }
        guard await registrations(for: tournament).count < tournament.maxPlayers else { throw RoomJoinError.full }

        // Copy the name in so the host's list doesn't need extra reads.
        let profile = try await db.collection("users").document(uid).getDocument().data()
        try await place.setData([
            "displayName": profile?["displayName"] as? String ?? "Player",
            "registeredAt": FieldValue.serverTimestamp()
        ])
        // Two players can take the last place at the same moment. The later one gives it back.
        let everyone = await registrations(for: tournament)
        if let position = everyone.firstIndex(where: { $0.id == uid }), position >= tournament.maxPlayers {
            try await place.delete()
            throw RoomJoinError.full
        }
        var updated = tournament
        updated.isRegistered = true
        updated.registeredCount = everyone.count
        return updated
    }

    // Withdrawing before the start frees the place.
    func withdraw(from tournament: Tournament) async throws -> Tournament {
        guard isFirebaseReady else { return try await sample.withdraw(from: tournament) }
        guard let uid else { throw RoomJoinError.notFound }
        try await registrationsRef(tournament.id).document(uid).delete()
        var updated = tournament
        updated.isRegistered = false
        updated.registeredCount = await registrations(for: tournament).count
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
        data["questions"] = await mix(for: tournament)
        data["createdAt"] = FieldValue.serverTimestamp()
        try await ref.setData(data)
        // The host takes a place like everyone else.
        if settings.hostPlays { return try await register(for: tournament) }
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
            data["questions"] = await mix(for: updated)
        }
        try await events.document(tournament.id).setData(data, merge: true)
        return updated
    }

    // A random mix needs different questions for every round. Empty for a normal quiz.
    private func mix(for tournament: Tournament) async -> [[String: Any]] {
        guard QuizSummary.isRandomMix(tournament.quizId) else { return [] }
        let questions = await QuestionPoolService.draw(tournament.questionsPerRound * tournament.rounds, in: tournament.category)
        QuestionPoolService.markSeen(questions)
        return QuestionPoolService.encode(questions)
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

    func remove(_ playerID: String, from tournament: Tournament) async throws {
        guard isFirebaseReady else { return }
        try await registrationsRef(tournament.id).document(playerID)
            .updateData(["removedAt": FieldValue.serverTimestamp()])
        await NotificationSender.send(to: playerID, icon: "person.slash", title: "Removed from \(tournament.name)",
                                      body: "The host took you out of this tournament.")
    }

    // MARK: Live tournament

    // Sends everything again when the event, a registration or an answer changes.
    func watch(_ tournament: Tournament) -> AsyncStream<TournamentSnapshot> {
        guard isFirebaseReady else { return sample.watch(tournament) }
        ServerClock.start()
        return AsyncStream { continuation in
            let feed = TournamentFeed(tournament: tournament, uid: uid) { continuation.yield($0) }
            feed.listen(event: events.document(tournament.id), registrations: registrationsRef(tournament.id),
                        plays: plays.whereField("tournamentId", isEqualTo: tournament.id))
            let task = Task { feed.setSavedMatches(await loadMatches(tournament.id)) }
            continuation.onTermination = { _ in
                task.cancel()
                Task { @MainActor in feed.stop() }
            }
        }
    }

    // Everyone in a round gets the same questions. A random mix has new ones for each
    // round. A quiz starts at a different question, so the order isn't the same.
    func questions(for tournament: Tournament, round: Int) async -> [LiveQuestion] {
        if QuizSummary.isRandomMix(tournament.quizId) {
            let data = try? await events.document(tournament.id).getDocument().data()
            let mix = QuestionPoolService.decode(data?["questions"], category: tournament.category)
            guard !mix.isEmpty else { return [] }
            // Starts over if a big tournament needs more than the pool has.
            return (0..<tournament.questionsPerRound).map { mix[((round - 1) * tournament.questionsPerRound + $0) % mix.count] }
        }
        var room = GameRoom(id: "\(tournament.id)-r\(round)", code: "", name: tournament.name,
                            hostName: tournament.hostName, quizTitle: tournament.quizTitle,
                            category: tournament.category, questionCount: tournament.questionsPerRound,
                            timerSeconds: tournament.timerSeconds, maxPlayers: 2)
        room.quizId = tournament.quizId
        room.shuffleAnswers = tournament.shuffleAnswers
        let all = await FirestoreRoomService().questions(for: room)
        guard !all.isEmpty else { return [] }
        let first = (round - 1) * 3 % all.count
        return Array(all[first...] + all[..<first])
    }

    func join(_ play: TournamentPlay) async throws {
        guard isFirebaseReady else { return }
        try await plays.document(play.id).setData([
            "tournamentId": play.tournamentId, "round": play.round,
            "uid": play.uid, "opponentId": play.opponentId, "pairKey": play.pairKey,
            "questionCount": play.questionCount, "timerSeconds": play.timerSeconds,
            "joinedAt": FieldValue.serverTimestamp(),
            "results": [Bool](), "seconds": [Double](), "points": 0
        ])
    }

    func save(_ play: TournamentPlay) async throws {
        guard isFirebaseReady else { return }
        var data: [String: Any] = ["results": play.results, "seconds": play.seconds, "points": play.points]
        // The server sets the times, because phone clocks can be wrong.
        if play.finishedAt != nil { data["finishedAt"] = FieldValue.serverTimestamp() }
        if play.leftAt != nil { data["leftAt"] = FieldValue.serverTimestamp() }
        try await plays.document(play.id).updateData(data)
    }

    // The winner isn't put in championId, which gave the prize without checking for fair play.
    func close(_ tournament: Tournament, state: TournamentState) async {
        guard isFirebaseReady, tournament.hostId == uid else { return }
        var data: [String: Any] = ["status": state.status.rawValue]
        if let champion = BracketBuilder.champion(state.matches) { data["champion"] = champion }
        if state.status == .cancelled { data["cancelReason"] = CancelReason.lowRegistration.rawValue }
        try? await events.document(tournament.id).updateData(data)
    }

    // MARK: Rewards

    // Each match is saved once under its own id, so opening the event again adds nothing.
    func collectRewards(_ snapshot: TournamentSnapshot, state: TournamentState) async -> TournamentRewards {
        guard isFirebaseReady, let uid, snapshot.savedMatches.isEmpty else { return .init() }
        let recorder = GameRecorder(userRef: db.collection("users").document(uid))
        let event = snapshot.tournament
        var rewards = TournamentRewards()

        for match in state.matches where match.isDecided && !match.isBye {
            guard let mine = snapshot.play(of: uid, round: match.round),
                  match.playerAId == uid || match.playerBId == uid else { continue }
            let won = match.winnerId == uid
            let blocked: Bool
            do { blocked = try await isBoosting(mine, decidedAt: state.decidedAt[match.id]) } catch { continue }
            if blocked { rewards.blockedRounds.insert(match.round) }

            let opponent = snapshot.play(of: mine.opponentId, round: match.round)
            let opponentName = (match.playerAId == uid ? match.playerB : match.playerA) ?? "Player"
            let myName = (match.playerAId == uid ? match.playerA : match.playerB) ?? "You"
            let xp = blocked ? 0 : XPEngine.multiplayer(correct: mine.correct, placement: won ? 1 : 2)
            let entry = HistoryEntry(id: "\(event.id)-r\(match.round)", title: "\(event.name) · \(BracketBuilder.roundName(match.round, of: state.totalRounds))",
                                     mode: .tournament, category: event.category, placement: won ? "1st of 2" : "2nd of 2",
                                     points: mine.points, correct: mine.correct, total: mine.questionCount, xp: xp, date: .now,
                                     standings: [
                                        MatchStanding(id: uid, place: won ? 1 : 2, name: myName, points: mine.points, isCurrentUser: true),
                                        MatchStanding(id: mine.opponentId, place: won ? 2 : 1, name: opponentName, points: opponent?.points ?? 0)
                                     ].sorted { $0.place < $1.place })
            var game = GameEvent(mode: .tournament, category: event.category, correct: mine.correct, total: mine.questionCount)
            // Blocked matches don't count for the win badges either.
            if !blocked {
                game.placement = won ? 1 : 2
                game.quickCorrect = zip(mine.results, mine.seconds).filter { $0 && $1 < ScoringEngine.quickAnswerSeconds }.count
                let half = mine.questionCount / 2
                let mineAtHalf = mine.results.prefix(half).filter { $0 }.count
                game.wasBehindAtHalf = mineAtHalf < (opponent?.results.prefix(half).filter { $0 }.count ?? 0)
            }
            if await recorder.record(entry, event: game, countsForWeek: true) != nil { rewards.newXP += xp }
        }

        let isChampion = state.phase == .finished && state.matches.first { $0.round == state.totalRounds }?.winnerId == uid
        // Winning with a given away match doesn't earn the prize.
        if isChampion && rewards.blockedRounds.isEmpty {
            let entry = HistoryEntry(id: "champion-\(event.id)", title: "Champion · \(event.name)",
                                     mode: .tournament, category: event.category, placement: "1st · Champion",
                                     points: 0, correct: 0, total: 0, xp: XPEngine.championBonus, date: .now)
            var game = GameEvent(mode: .tournament, category: event.category, correct: 0, total: 0)
            game.isChampion = true
            if await recorder.record(entry, event: game, countsForWeek: true) != nil { rewards.newXP += XPEngine.championBonus }
        }
        return rewards
    }

    // Looks at every match these two had, in all tournaments, up to this one.
    private func isBoosting(_ play: TournamentPlay, decidedAt: Date?) async throws -> Bool {
        guard !play.opponentId.isEmpty else { return false }
        let snapshot = try await plays.whereField("pairKey", isEqualTo: play.pairKey).getDocuments(source: .server)
        let shared = snapshot.documents.compactMap { Self.decodePlay($0.data()) }
            .filter { $0.joinedAt <= play.joinedAt.addingTimeInterval(TournamentSchedule.joinWindow) }
        return FairPlay.isBoosting(shared, now: decidedAt ?? play.joinedAt)
    }

    // MARK: Helpers

    private func registrationsRef(_ id: String) -> CollectionReference {
        events.document(id).collection("registrations")
    }

    private func matchesRef(_ id: String) -> CollectionReference {
        events.document(id).collection("matches")
    }

    // Only events from before the automatic rounds have these.
    private func loadMatches(_ id: String) async -> [BracketMatch] {
        let snapshot = try? await matchesRef(id).getDocuments()
        return (snapshot?.documents ?? []).compactMap { document in
            let data = document.data()
            guard let round = data["round"] as? Int else { return nil }
            return BracketMatch(id: document.documentID, round: round,
                                playerA: data["playerA"] as? String, playerB: data["playerB"] as? String,
                                winner: data["winner"] as? String, isBye: data["isBye"] as? Bool ?? false,
                                playerAId: data["playerAId"] as? String, playerBId: data["playerBId"] as? String,
                                savedSide: (data["winnerSide"] as? String).flatMap(MatchSide.init))
        }
        .sorted { ($0.round, $0.slot) < ($1.round, $1.slot) }
    }

    // Adds the players and works out if the event is running or over.
    private func load(_ document: DocumentSnapshot) async throws -> Tournament? {
        guard let data = document.data(), var tournament = Self.decode(data, id: document.documentID) else { return nil }
        let documents = try await registrationsRef(tournament.id).getDocuments().documents
        // Finished events keep everyone, also demo players added later.
        let players = Self.decodePlayers(documents, startAt: tournament.canEdit ? tournament.startAt : .distantFuture)
        tournament.registeredCount = players.filter { $0.removedAt == nil }.count
        tournament.isRegistered = players.contains { $0.id == uid }
        // Live was only saved by the old version, where the host ran the rounds.
        if tournament.status == .live { tournament.status = .completed }
        if tournament.canEdit && ServerClock.now >= tournament.startAt {
            let answers = try await plays.whereField("tournamentId", isEqualTo: tournament.id).getDocuments().documents
            let snapshot = TournamentSnapshot(tournament: tournament, registrations: players,
                                              plays: answers.compactMap { Self.decodePlay($0.data()) })
            tournament.status = snapshot.state(at: ServerClock.now).status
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

    // In sign-up order. Anyone who got in after the start doesn't have a place.
    static func decodePlayers(_ documents: [QueryDocumentSnapshot], startAt: Date) -> [TournamentRegistration] {
        documents.compactMap { document -> (TournamentRegistration, Date)? in
            let data = document.data(with: .estimate)
            let registeredAt = (data["registeredAt"] as? Timestamp)?.dateValue() ?? .distantPast
            guard registeredAt < startAt else { return nil }
            return (TournamentRegistration(id: document.documentID, name: data["displayName"] as? String ?? "Player",
                                           removedAt: (data["removedAt"] as? Timestamp)?.dateValue()), registeredAt)
        }
        .sorted { ($0.1, $0.0.id) < ($1.1, $1.0.id) }
        .map(\.0)
    }

    static func decodePlay(_ data: [String: Any]) -> TournamentPlay? {
        guard let tournamentId = data["tournamentId"] as? String, let round = data["round"] as? Int,
              let uid = data["uid"] as? String,
              let joinedAt = (data["joinedAt"] as? Timestamp)?.dateValue() else { return nil }
        return TournamentPlay(tournamentId: tournamentId, round: round, uid: uid,
                              opponentId: data["opponentId"] as? String ?? "",
                              questionCount: data["questionCount"] as? Int ?? 10,
                              timerSeconds: data["timerSeconds"] as? Int ?? 20, joinedAt: joinedAt,
                              results: data["results"] as? [Bool] ?? [],
                              seconds: (data["seconds"] as? [NSNumber] ?? []).map(\.doubleValue),
                              points: data["points"] as? Int ?? 0,
                              finishedAt: (data["finishedAt"] as? Timestamp)?.dateValue(),
                              leftAt: (data["leftAt"] as? Timestamp)?.dateValue())
    }
}

// Listens to one tournament and puts its parts together.
private final class TournamentFeed {
    private var snapshot: TournamentSnapshot
    private let uid: String?
    private let onChange: (TournamentSnapshot) -> Void
    private var listeners: [ListenerRegistration] = []
    // Nothing is sent until every part has come from the server. With half of
    // it, a player could look absent.
    private var missing: Set<String> = ["event", "players", "plays", "matches"]

    init(tournament: Tournament, uid: String?, onChange: @escaping (TournamentSnapshot) -> Void) {
        snapshot = TournamentSnapshot(tournament: tournament)
        self.uid = uid
        self.onChange = onChange
    }

    func listen(event: DocumentReference, registrations: CollectionReference, plays: Query) {
        listeners.append(event.addSnapshotListener(includeMetadataChanges: true) { [weak self] document, _ in
            guard let self, let document, isReady("event", document.metadata), let data = document.data(),
                  var latest = FirestoreTournamentService.decode(data, id: document.documentID) else { return }
            latest.registeredCount = snapshot.tournament.registeredCount
            latest.isRegistered = snapshot.tournament.isRegistered
            snapshot.tournament = latest
            send()
        })
        listeners.append(registrations.addSnapshotListener(includeMetadataChanges: true) { [weak self] result, _ in
            guard let self, let result, isReady("players", result.metadata) else { return }
            let players = FirestoreTournamentService.decodePlayers(result.documents, startAt: snapshot.tournament.startAt)
            snapshot.registrations = players
            snapshot.tournament.registeredCount = players.filter { $0.removedAt == nil }.count
            snapshot.tournament.isRegistered = players.contains { $0.id == self.uid }
            send()
        })
        listeners.append(plays.addSnapshotListener(includeMetadataChanges: true) { [weak self] result, _ in
            guard let self, let result, isReady("plays", result.metadata) else { return }
            snapshot.plays = result.documents.compactMap {
                FirestoreTournamentService.decodePlay($0.data(with: .estimate))
            }
            send()
        })
    }

    func setSavedMatches(_ matches: [BracketMatch]) {
        snapshot.savedMatches = matches
        missing.remove("matches")
        send()
    }

    func stop() {
        listeners.forEach { $0.remove() }
        listeners = []
    }

    // The first answer has to come from the server. After that the phone's copy is fine.
    private func isReady(_ part: String, _ metadata: SnapshotMetadata) -> Bool {
        if missing.contains(part) && metadata.isFromCache { return false }
        missing.remove(part)
        return true
    }

    private func send() {
        if missing.isEmpty { onChange(snapshot) }
    }
}
