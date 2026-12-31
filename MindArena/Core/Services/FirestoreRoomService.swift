//
//  FirestoreRoomService.swift
//  MindArena
//
//  Created by Ali Hussain on 12/12/2026.
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

// Rooms saved in Firestore. Each room is rooms/{roomId} and the people in it
// are rooms/{roomId}/players/{uid}. Previews have no Firebase, so they use
// the sample version instead.
struct FirestoreRoomService: RoomServiceProtocol {
    private let sample = MockRoomService()

    // Previews have Firebase set up but nobody signed in, so they use samples.
    private var isFirebaseReady: Bool { FirebaseApp.app() != nil && Auth.auth().currentUser != nil }
    private var db: Firestore { Firestore.firestore() }
    private var rooms: CollectionReference { db.collection("rooms") }
    private var uid: String? { Auth.auth().currentUser?.uid }

    var syncsLive: Bool { isFirebaseReady }

    // MARK: Browsing and joining

    func openRooms() async -> [GameRoom] {
        guard isFirebaseReady else { return await sample.openRooms() }
        do {
            let snapshot = try await rooms
                .whereField("visibility", isEqualTo: RoomVisibility.public.rawValue)
                .whereField("status", isEqualTo: RoomStatus.lobby.rawValue)
                .getDocuments()
            var found: [GameRoom] = []
            for document in snapshot.documents {
                // Rooms a host opened long ago and forgot aren't shown.
                guard var room = Self.decodeRoom(document.data(), id: document.documentID),
                      !Self.isAbandoned(document.data()),
                      // Your own room is opened as its host, not joined from the list.
                      room.hostId != uid else { continue }
                try await loadPlayers(into: &room)
                found.append(room)
            }
            return found.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
        } catch {
            return []
        }
    }

    // Finds a room by its code and checks the player is allowed in.
    func room(withCode code: String) async throws -> GameRoom {
        guard isFirebaseReady else { return try await sample.room(withCode: code) }
        let snapshot = try await rooms
            .whereField("code", isEqualTo: code.uppercased())
            .limit(to: 1)
            .getDocuments()
        guard let document = snapshot.documents.first,
              var room = Self.decodeRoom(document.data(), id: document.documentID) else {
            throw RoomJoinError.notFound
        }
        if Self.isAbandoned(document.data()) { throw RoomJoinError.closed }
        try await loadPlayers(into: &room)
        try check(room)
        return room
    }

    // A lobby older than 6 hours, or a game that started that long ago.
    private static func isAbandoned(_ data: [String: Any]) -> Bool {
        guard let created = (data["createdAt"] as? Timestamp)?.dateValue() else { return false }
        return Date.now.timeIntervalSince(created) > 6 * 3600
    }

    // Loads a room without the join checks, for the host going back to their own room.
    func room(withID id: String) async -> GameRoom? {
        guard isFirebaseReady,
              let data = try? await rooms.document(id).getDocument().data(),
              var room = Self.decodeRoom(data, id: id) else { return nil }
        try? await loadPlayers(into: &room)
        return room
    }

    func join(_ room: GameRoom, as player: RoomPlayer) async throws -> GameRoom {
        guard isFirebaseReady else { return try await sample.join(room, as: player) }
        // Load it again so we check the latest status and player count.
        let roomRef = rooms.document(room.id)
        let snapshot = try await roomRef.getDocument()
        guard let data = snapshot.data(), var latest = Self.decodeRoom(data, id: room.id) else {
            throw RoomJoinError.notFound
        }
        try await loadPlayers(into: &latest)
        try check(latest)

        let playerRef = roomRef.collection("players").document(player.id)
        if latest.players.contains(where: { $0.id == player.id }) {
            // Coming back to a room they were already in.
            try await playerRef.updateData(["status": PlayerConnection.connected.rawValue])
        } else {
            try await playerRef.setData([
                "nickname": player.nickname,
                "level": player.level,
                "isReady": player.isReady,
                "score": 0,
                "correctCount": 0,
                "status": PlayerConnection.connected.rawValue,
                "joinedAt": FieldValue.serverTimestamp()
            ])
            // Two players can take the last seat at the same moment. The later one gives it back.
            var now = latest
            try await loadPlayers(into: &now)
            if let seat = now.players.firstIndex(where: { $0.id == player.id }), seat >= now.maxPlayers {
                try await playerRef.delete()
                throw RoomJoinError.full
            }
            latest.players.append(player)
        }
        return latest
    }

    func setReady(_ isReady: Bool, playerID: String, in room: GameRoom) async {
        guard isFirebaseReady else { return }
        try? await rooms.document(room.id).collection("players").document(playerID)
            .updateData(["isReady": isReady])
    }

    // Leaving the lobby frees the seat.
    func leave(_ room: GameRoom, playerID: String) async {
        guard isFirebaseReady else { return }
        try? await rooms.document(room.id).collection("players").document(playerID).delete()
    }

    // MARK: Host actions

    func publishedQuizzes() async -> [QuizSummary] {
        await FirestoreQuizService().publishedQuizzes()
    }

    func createRoom(_ settings: RoomSettings, hostName: String) async throws -> GameRoom {
        guard isFirebaseReady else { return try await sample.createRoom(settings, hostName: hostName) }
        guard let quiz = settings.quiz, let uid else { throw RoomJoinError.notFound }

        // Making the reference first gives us the new room's id.
        let ref = rooms.document()
        var room = GameRoom(id: ref.documentID, code: try await uniqueCode(),
                            name: settings.name.trimmingCharacters(in: .whitespaces),
                            hostName: hostName, quizTitle: quiz.title, category: quiz.category,
                            questionCount: quiz.questionCount, timerSeconds: settings.timerSeconds,
                            maxPlayers: settings.playerLimit, visibility: settings.visibility,
                            shuffleAnswers: settings.shuffleAnswers,
                            allowSpectators: settings.allowSpectators,
                            hostId: uid, startMode: settings.startMode)
        room.quizId = quiz.id
        room.hostPlays = settings.hostPlays
        room.resultSeconds = settings.resultSeconds
        // Picked now and saved with the room, so every player gets the same ones.
        var mix: [LiveQuestion] = []
        if quiz.isRandomMix {
            mix = await QuestionPoolService.draw(quiz.questionCount, in: quiz.category)
            room.questionCount = mix.count
        }
        var data = Self.encode(room)
        data["quizId"] = quiz.id
        if quiz.isRandomMix {
            data["questions"] = QuestionPoolService.encode(mix)
            QuestionPoolService.markSeen(mix)
        }
        data["createdAt"] = FieldValue.serverTimestamp()
        try await ref.setData(data)
        return room
    }

    // Removed players keep their doc (and points) so they can't join again.
    func remove(playerID: String, from room: GameRoom) async {
        guard isFirebaseReady else { return }
        try? await rooms.document(room.id).collection("players").document(playerID)
            .updateData(["status": PlayerConnection.removed.rawValue, "isReady": false])
        await NotificationSender.send(to: playerID, icon: "person.badge.minus", title: "Removed from \(room.name)",
                                      body: "The host removed you from this room. Any points you earned are kept.")
    }

    // Away for more than 45 s. The doc and its points stay for the standings.
    func markLeft(playerID: String, in room: GameRoom) async {
        guard isFirebaseReady else { return }
        try? await rooms.document(room.id).collection("players").document(playerID)
            .updateData(["status": PlayerConnection.left.rawValue])
    }

    func start(_ room: GameRoom) async {
        guard isFirebaseReady else { return }
        try? await rooms.document(room.id).updateData([
            "status": RoomStatus.live.rawValue,
            "currentQuestionIndex": 0,
            "questionStartedAt": FieldValue.serverTimestamp()
        ])
    }

    // Ends the game for everyone. Scores stay so results can be shown.
    func close(_ room: GameRoom) async {
        guard isFirebaseReady else { return }
        try? await rooms.document(room.id).updateData([
            "status": RoomStatus.ended.rawValue,
            "endedAt": FieldValue.serverTimestamp()
        ])
    }

    // MARK: Live match

    // The room's questions in order. Empty means they couldn't be loaded. Sample questions
    // would be different from what the other players see, so the screens wait and try again.
    func questions(for room: GameRoom) async -> [LiveQuestion] {
        guard isFirebaseReady, !room.quizId.isEmpty else { return await sample.questions(for: room) }
        if QuizSummary.isRandomMix(room.quizId) {
            let data = try? await rooms.document(room.id).getDocument().data()
            return QuestionPoolService.decode(data?["questions"], category: room.category)
        }
        let loaded = await quizQuestions(room.quizId, category: room.category)
        return room.shuffleAnswers ? loaded.map { Self.shuffled($0, seed: room.id) } : loaded
    }

    // A quiz's own questions, without the ones an admin rejected.
    func quizQuestions(_ quizId: String, category: CategoryToken) async -> [LiveQuestion] {
        let snapshot = try? await db.collection("quizzes").document(quizId)
            .collection("questions").order(by: "order").getDocuments()
        return (snapshot?.documents ?? []).compactMap { document in
            guard document.data()["reviewStatus"] as? String != "rejected" else { return nil }
            return QuestionPoolService.decode(document.data(), id: document.documentID, category: category)
        }
    }

    // Moves everyone to a question and restarts the timer.
    func showQuestion(_ index: Int, in room: GameRoom) async {
        guard isFirebaseReady else { return }
        try? await rooms.document(room.id).updateData([
            "status": RoomStatus.live.rawValue,
            "currentQuestionIndex": index,
            "questionStartedAt": FieldValue.serverTimestamp(),
            "pausedAt": FieldValue.delete()
        ])
    }

    // Freezes the timer. Answers already sent are kept.
    func pause(_ room: GameRoom) async {
        guard isFirebaseReady else { return }
        try? await rooms.document(room.id).updateData([
            "status": RoomStatus.paused.rawValue,
            "pausedAt": FieldValue.serverTimestamp()
        ])
    }

    // Moves the start time forward by the time spent paused, so the timer carries on where it stopped.
    func resume(_ room: GameRoom) async {
        guard isFirebaseReady else { return }
        let ref = rooms.document(room.id)
        guard let data = try? await ref.getDocument().data() else { return }
        let started = (data["questionStartedAt"] as? Timestamp)?.dateValue() ?? ServerClock.now
        let paused = (data["pausedAt"] as? Timestamp)?.dateValue() ?? ServerClock.now
        let newStart = ServerClock.now.addingTimeInterval(-paused.timeIntervalSince(started))
        try? await ref.updateData([
            "status": RoomStatus.live.rawValue,
            "questionStartedAt": Timestamp(date: newStart),
            "pausedAt": FieldValue.delete()
        ])
    }

    // Nothing to do if the host had paused, the timer was already frozen.
    func hostReturned(droppedAt: Date, to room: GameRoom) async {
        guard isFirebaseReady else { return }
        let ref = rooms.document(room.id)
        guard let data = try? await ref.getDocument().data(),
              data["status"] as? String == RoomStatus.live.rawValue,
              let started = (data["questionStartedAt"] as? Timestamp)?.dateValue() else { return }
        let away = ServerClock.now.timeIntervalSince(max(droppedAt, started))
        guard away > 0 else { return }
        try? await ref.updateData(["questionStartedAt": Timestamp(date: started.addingTimeInterval(away))])
    }

    func savedAnswers(of playerID: String, in room: GameRoom) async -> [RoomAnswer] {
        guard isFirebaseReady else { return [] }
        let snapshot = try? await rooms.document(room.id).collection("answers")
            .whereField("uid", isEqualTo: playerID).getDocuments()
        return (snapshot?.documents ?? []).compactMap { document in
            let data = document.data()
            guard let index = data["questionIndex"] as? Int, let choice = data["choiceIndex"] as? Int else { return nil }
            return RoomAnswer(playerID: playerID, questionIndex: index, choice: choice,
                              isCorrect: data["isCorrect"] as? Bool ?? false,
                              points: data["points"] as? Int ?? 0,
                              secondsTaken: Double(data["timeTakenMs"] as? Int ?? 0) / 1000)
        }
    }

    // Saves the answer and adds the points to the player's score in one go.
    // The rules refuse late or second answers, and then the score isn't added either.
    func submit(_ answer: RoomAnswer, in room: GameRoom) async -> Bool {
        guard isFirebaseReady else { return true }
        let roomRef = rooms.document(room.id)
        let batch = db.batch()
        batch.setData([
            "uid": answer.playerID,
            "questionIndex": answer.questionIndex,
            "choiceIndex": answer.choice,
            "isCorrect": answer.isCorrect,
            "points": answer.points,
            "timeTakenMs": Int(answer.secondsTaken * 1000),
            "answeredAt": FieldValue.serverTimestamp()
        ], forDocument: roomRef.collection("answers").document("\(answer.playerID)_\(answer.questionIndex)"))
        batch.updateData([
            "score": FieldValue.increment(Int64(answer.points)),
            "correctCount": FieldValue.increment(Int64(answer.isCorrect ? 1 : 0)),
            "answeredIndex": answer.questionIndex
        ], forDocument: roomRef.collection("players").document(answer.playerID))
        do {
            try await batch.commit()
            return true
        } catch {
            return false
        }
    }

    func hostDashboard() async -> HostDashboard {
        guard isFirebaseReady, let uid else { return await sample.hostDashboard() }
        do {
            let snapshot = try await rooms.whereField("hostId", isEqualTo: uid).getDocuments()
            var hosted: [GameRoom] = []
            var playersToday = 0
            let startOfDay = Calendar.current.startOfDay(for: .now)
            for document in snapshot.documents {
                guard var room = Self.decodeRoom(document.data(), id: document.documentID),
                      room.status != .ended else { continue }
                // Closes the host's old rooms, so they don't pile up.
                if Self.isAbandoned(document.data()) {
                    await close(room)
                    continue
                }
                try await loadPlayers(into: &room)
                hosted.append(room)
                let created = (document.data()["createdAt"] as? Timestamp)?.dateValue() ?? .now
                if created >= startOfDay { playersToday += room.players.count }
            }
            let live = hosted.filter { $0.status == .live || $0.status == .paused }
            // A live game comes first, otherwise a lobby the host left open.
            let featured = live.first ?? hosted.first { $0.status == .lobby }
            let upcoming = await FirestoreTournamentService().hostedTournaments()
                .filter { $0.status != .completed && $0.status != .cancelled }
            return HostDashboard(liveGames: live.count, scheduledEvents: upcoming.count,
                                 playersToday: playersToday, liveRoom: featured,
                                 liveQuestion: featured?.currentQuestion ?? 1, upcoming: upcoming)
        } catch {
            return HostDashboard(liveGames: 0, scheduledEvents: 0, playersToday: 0,
                                 liveRoom: nil, liveQuestion: 1, upcoming: [])
        }
    }

    // Standings from the scores saved during the match. Removed players keep their points.
    func result(for room: GameRoom) async -> MatchResult {
        guard isFirebaseReady, let uid else { return await sample.result(for: room) }
        var latest = room
        try? await loadPlayers(into: &latest)
        let everyone = latest.players + latest.removedPlayers
        let standings = MatchStanding.ranked(everyone, myID: uid)
        let me = everyone.first { $0.id == uid }
        let place = standings.first(where: \.isCurrentUser)?.place ?? standings.count + 1
        let correct = me?.correctCount ?? 0
        let total = max(room.questionCount, 1)
        let accuracy = Double(correct) / Double(total)
        let tip = accuracy >= 0.8 ? "Your strength: \(room.categoryName). Try a harder quiz next time."
            : accuracy >= 0.5 ? "Good effort. Review the answers you missed to lift your score."
            : "Practise \(room.categoryName) against Atlas to build up speed and accuracy."
        let isDraw = MatchOutcome(standings) == .draw
        var result = MatchResult(quizTitle: room.quizTitle, points: me?.score ?? 0, correct: correct, total: total,
                                 xpEarned: XPEngine.multiplayer(correct: correct, placement: place, isDraw: isDraw),
                                 standings: standings, strengthTip: tip)
        // Tournament matches always give the full XP, the players don't pick each other.
        guard room.tournamentId.isEmpty, result.xpEarned > 0 else { return result }
        // Demo players come back in every demo, so they don't count as the same player.
        let others = Set(everyone.map(\.id)).subtracting([uid]).filter { !DemoPlayers.isDemo($0) }
        let together = XPEngine.gamesTogether(with: others, in: await recentGames(of: uid, except: room.id))
        let isPrivate = room.visibility == .private
        let played = await GameRecorder(userRef: db.collection("users").document(uid))
            .timesPlayed(quizID: room.quizId, except: room.id)
        result.xpEarned = XPEngine.room(correct: correct, placement: place, isDraw: isDraw,
                                        isPrivate: isPrivate, gamesTogether: together,
                                        timesPlayed: played)
        if together >= XPEngine.maxGamesTogether {
            result.xpNote = "No XP: you already played \(XPEngine.maxGamesTogether) games with the same player in 24 hours."
        } else {
            let privateNote = isPrivate ? "Private rooms give \(XPEngine.privateRoomPercent)% XP." : nil
            let notes = [privateNote, XPEngine.replayNote(timesPlayed: played)].compactMap { $0 }
            result.xpNote = notes.isEmpty ? nil : notes.joined(separator: " ")
        }
        return result
    }

    // The other players in each room game this user finished in the last 24 hours.
    private func recentGames(of uid: String, except roomID: String) async -> [[String]] {
        let start = ServerClock.now.addingTimeInterval(-XPEngine.gamesTogetherWindow)
        let snapshot = try? await db.collection("users").document(uid).collection("history")
            .whereField("date", isGreaterThan: Timestamp(date: start)).getDocuments()
        return (snapshot?.documents ?? [])
            .filter { $0.documentID != roomID }
            .compactMap { $0.data()["playerIDs"] as? [String] }
    }

    // The player's own answers next to each question.
    func answerReview(for room: GameRoom) async -> [AnswerReviewItem] {
        guard isFirebaseReady, let uid else { return await sample.answerReview(for: room) }
        let questions = await questions(for: room)
        let snapshot = try? await rooms.document(room.id).collection("answers")
            .whereField("uid", isEqualTo: uid).getDocuments()
        var chosen: [Int: Int] = [:]
        for document in snapshot?.documents ?? [] {
            let data = document.data()
            if let index = data["questionIndex"] as? Int, let choice = data["choiceIndex"] as? Int {
                chosen[index] = choice
            }
        }
        return questions.enumerated().map { index, question in
            AnswerReviewItem(id: question.id, number: index + 1, question: question.text,
                             options: question.options, correctIndex: question.correctIndex,
                             chosenIndex: chosen[index], explanation: question.explanation)
        }
    }

    // MARK: Live updates

    // Listens to the room and its players together and sends back the merged room.
    func listen(to room: GameRoom, onChange: @escaping (GameRoom) -> Void) -> RoomListener {
        guard isFirebaseReady else { return RoomListener {} }
        ServerClock.start()
        let latest = LatestRoom(room)
        let roomRef = rooms.document(room.id)

        let roomListener = roomRef.addSnapshotListener { snapshot, _ in
            // Estimate fills in server times that are still being written.
            guard let snapshot, let data = snapshot.data(with: .estimate),
                  var updated = Self.decodeRoom(data, id: snapshot.documentID) else { return }
            // A new question means nobody has answered it yet.
            updated.players = latest.room.players.map { player in
                var player = player
                player.hasAnswered = player.answeredIndex == updated.questionIndex
                return player
            }
            updated.removedIDs = latest.room.removedIDs
            updated.removedPlayers = latest.room.removedPlayers
            latest.room = updated
            onChange(updated)
        }
        let playersListener = roomRef.collection("players")
            .order(by: "joinedAt")
            .addSnapshotListener { snapshot, _ in
                guard let snapshot else { return }
                Self.apply(snapshot.documents, to: &latest.room)
                onChange(latest.room)
            }
        return RoomListener {
            roomListener.remove()
            playersListener.remove()
        }
    }

    // MARK: Helpers

    // The same rules the room code screen explains to the player.
    private func check(_ room: GameRoom) throws {
        let me = uid ?? ""
        if room.removedIDs.contains(me) { throw RoomJoinError.removed }
        // Someone whose 45 s seat ran out can't come back into the same match.
        let alreadyIn = room.players.contains { $0.id == me && $0.connection != .left }
        switch room.status {
        case .ended:
            throw RoomJoinError.closed
        case .live, .paused:
            if !alreadyIn { throw RoomJoinError.alreadyStarted }
        case .lobby:
            if !alreadyIn && room.isFull { throw RoomJoinError.full }
        }
    }

    private func loadPlayers(into room: inout GameRoom) async throws {
        let snapshot = try await rooms.document(room.id).collection("players")
            .order(by: "joinedAt")
            .getDocuments()
        Self.apply(snapshot.documents, to: &room)
    }

    // Makes a code and tries again if another room already has it.
    private func uniqueCode() async throws -> String {
        for _ in 0..<5 {
            let code = GameRoom.makeCode()
            let taken = try await rooms.whereField("code", isEqualTo: code).limit(to: 1).getDocuments()
            if taken.documents.isEmpty { return code }
        }
        throw RoomJoinError.notFound
    }

    // MARK: Firestore mapping

    // Shuffles the answers the same way on every phone, using the room id and
    // question id as the seed, and keeps track of where the right answer went.
    private static func shuffled(_ question: LiveQuestion, seed: String) -> LiveQuestion {
        let offset = (seed + question.id).unicodeScalars.reduce(0) { $0 + Int($1.value) } % question.options.count
        var moved = question
        moved.options = Array(question.options[offset...] + question.options[..<offset])
        moved.correctIndex = (question.correctIndex - offset + question.options.count) % question.options.count
        return moved
    }

    private static func apply(_ documents: [QueryDocumentSnapshot], to room: inout GameRoom) {
        var players: [RoomPlayer] = []
        var removedPlayers: [RoomPlayer] = []
        for document in documents {
            let data = document.data()
            let status = (data["status"] as? String).flatMap(PlayerConnection.init) ?? .connected
            // Players who left mid-game stay in the list, so their points still count in the standings.
            let answeredIndex = data["answeredIndex"] as? Int ?? -1
            let player = RoomPlayer(
                id: document.documentID,
                nickname: data["nickname"] as? String ?? "Player",
                level: data["level"] as? Int ?? 1,
                isReady: data["isReady"] as? Bool ?? false,
                score: data["score"] as? Int ?? 0,
                correctCount: data["correctCount"] as? Int ?? 0,
                connection: status,
                hasAnswered: answeredIndex == room.questionIndex,
                answeredIndex: answeredIndex
            )
            // Removed players are kept apart so they don't take a seat.
            if status == .removed {
                removedPlayers.append(player)
            } else {
                players.append(player)
            }
        }
        room.players = players
        room.removedPlayers = removedPlayers
        room.removedIDs = Set(removedPlayers.map(\.id))
    }

    static func decodeRoom(_ data: [String: Any], id: String) -> GameRoom? {
        guard let code = data["code"] as? String,
              let name = data["name"] as? String,
              let category = (data["category"] as? String).flatMap(CategoryToken.init) else { return nil }
        return GameRoom(
            id: id, code: code, name: name,
            hostName: data["hostName"] as? String ?? "Host",
            quizTitle: data["quizTitle"] as? String ?? name,
            category: category,
            questionCount: data["questionCount"] as? Int ?? 10,
            timerSeconds: data["timerSeconds"] as? Int ?? 20,
            maxPlayers: data["maxPlayers"] as? Int ?? 4,
            visibility: (data["visibility"] as? String).flatMap(RoomVisibility.init) ?? .public,
            status: (data["status"] as? String).flatMap(RoomStatus.init) ?? .lobby,
            shuffleAnswers: data["shuffleAnswers"] as? Bool ?? false,
            allowSpectators: data["allowSpectators"] as? Bool ?? false,
            currentQuestion: (data["currentQuestionIndex"] as? Int ?? 0) + 1,
            hostId: data["hostId"] as? String ?? "",
            startMode: (data["startMode"] as? String).flatMap(StartMode.init) ?? .hostStarts,
            quizId: data["quizId"] as? String ?? "",
            questionStartedAt: (data["questionStartedAt"] as? Timestamp)?.dateValue(),
            pausedAt: (data["pausedAt"] as? Timestamp)?.dateValue(),
            tournamentId: data["tournamentId"] as? String ?? "",
            hostPlays: data["hostPlays"] as? Bool ?? false,
            resultSeconds: data["resultSeconds"] as? Int ?? 3
        )
    }

    static func encode(_ room: GameRoom) -> [String: Any] {
        [
            "code": room.code,
            "name": room.name,
            "hostId": room.hostId,
            "hostName": room.hostName,
            "quizTitle": room.quizTitle,
            "category": room.category.rawValue,
            "questionCount": room.questionCount,
            "timerSeconds": room.timerSeconds,
            "maxPlayers": room.maxPlayers,
            "visibility": room.visibility.rawValue,
            "status": room.status.rawValue,
            "startMode": room.startMode.rawValue,
            "shuffleAnswers": room.shuffleAnswers,
            "allowSpectators": room.allowSpectators,
            "currentQuestionIndex": room.currentQuestion - 1,
            "hostPlays": room.hostPlays,
            "resultSeconds": room.resultSeconds
        ]
    }
}

// The two listeners both update this, so each one sees the other's last change.
private final class LatestRoom {
    var room: GameRoom

    init(_ room: GameRoom) {
        self.room = room
    }
}
