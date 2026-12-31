//
//  DemoPlayers.swift
//  MindArena
//
//  Created by Hamza on 30/12/2026.
//

import Foundation
import FirebaseFirestore

// The switches on the admin's Demo mode screen, saved in config/demo.
struct DemoSettings: Hashable {
    // Hosts can add demo players, and phones answer for the ones in tournaments.
    var isOn = false
    // Demo players make more mistakes against real people.
    var realPlayersWin = true
    // Demo players answer in a few seconds, so rounds are short.
    var fastAnswers = false
}

// Made-up players for the demo. They have no phone, so in a room the host's phone answers
// for them and in a tournament any signed-in phone does (see DemoDirector).
enum DemoPlayers {
    // Fake ids start with this, real players have a Firebase uid.
    static let prefix = "demo-"

    // 160 different names, enough for the biggest room.
    static let names: [String] = {
        let first = ["Sam", "Jo", "Lee", "Mia", "Noah", "Ava", "Omar", "Lina", "Zara", "Ethan",
                     "Sara", "Leo", "Hana", "Ryan", "Kai", "Nora", "Adam", "Layla", "Yusuf", "Ella"]
        let last = ["Patel", "Chen", "Kim", "Torres", "Haddad", "Saleh", "Brooks", "Nguyen"]
        return last.indices.flatMap { shift in
            first.indices.map { "\(first[$0]) \(last[($0 + shift) % last.count])" }
        }
    }()

    static func isDemo(_ id: String?) -> Bool { id?.hasPrefix(prefix) == true }

    static func id(for name: String) -> String {
        prefix + name.lowercased().replacingOccurrences(of: " ", with: "-")
    }

    // Names nobody there has yet, different ones each time.
    static func newNames(_ count: Int, taken: Set<String>) -> [String] {
        Array(names.filter { !taken.contains(id(for: $0)) }.shuffled().prefix(max(count, 0)))
    }

    // MARK: Answers

    struct Answer: Equatable {
        let isCorrect: Bool
        let seconds: Double
    }

    // The same player, game and question always give the same answer, so two phones
    // can never disagree. Every player has their own skill and speed.
    static func answer(player: String, game: String, round: Int = 1, index: Int, difficulty: Difficulty,
                       timerSeconds: Int, facesRealPlayer: Bool, settings: DemoSettings) -> Answer {
        var person = SeededGenerator("\(game)|\(player)")
        let skill = Double.random(in: 0.45...0.9, using: &person)
        let pace = Double.random(in: 4...11, using: &person)

        var question = SeededGenerator("\(game)|\(player)|\(round)|\(index)")
        let harder = switch difficulty {
        case .easy: 0.08
        case .medium: 0.0
        case .hard: -0.1
        }
        let accuracy = settings.realPlayersWin && facesRealPlayer ? 0.3 : skill + harder
        let isCorrect = Double.random(in: 0..<1, using: &question) < accuracy
        let seconds = settings.fastAnswers ? Double.random(in: 3...4.5, using: &question)
                                           : pace + Double.random(in: -1...3, using: &question)
        // Always before the time runs out. Without a timer that's 15 s.
        let limit = Double(max((timerSeconds > 0 ? timerSeconds : 15) - 1, 1))
        return Answer(isCorrect: isCorrect, seconds: min(seconds, limit))
    }

    // MARK: Tournaments

    enum Move: Equatable {
        case join(TournamentPlay)
        case answer(TournamentPlay)

        var play: TournamentPlay {
            switch self {
            case .join(let play), .answer(let play): play
            }
        }
    }

    // What the demo players in the current round should do by now. patience makes a phone
    // wait a little longer, so usually only one phone sends each answer.
    static func moves(in snapshot: TournamentSnapshot, state: TournamentState, questions: [LiveQuestion],
                      settings: DemoSettings, now: Date, patience: TimeInterval = 0) -> [Move] {
        guard case .playing(let round) = state.phase, !questions.isEmpty else { return [] }
        let time = now.addingTimeInterval(-patience)
        var moves: [Move] = []
        for match in state.matches where match.round == round && match.isReady && !match.isDecided {
            for (uid, opponent) in [(match.playerAId, match.playerBId), (match.playerBId, match.playerAId)] {
                guard let uid, isDemo(uid) else { continue }
                if let play = snapshot.play(of: uid, round: round) {
                    let next = progress(of: play, facesRealPlayer: !isDemo(opponent), questions: questions,
                                        settings: settings, time: time, now: now)
                    if let next { moves.append(.answer(next)) }
                } else {
                    // They don't all open the match in the same second.
                    var generator = SeededGenerator("\(snapshot.tournament.id)|\(uid)|join\(round)")
                    let joinAt = state.roundStart.addingTimeInterval(.random(in: 0.5...5, using: &generator))
                    guard time >= joinAt, now <= state.roundStart.addingTimeInterval(TournamentSchedule.joinWindow) else { continue }
                    moves.append(.join(TournamentPlay(
                        tournamentId: snapshot.tournament.id, round: round, uid: uid, opponentId: opponent ?? "",
                        questionCount: snapshot.tournament.questionsPerRound,
                        timerSeconds: snapshot.tournament.timerSeconds, joinedAt: now)))
                }
            }
        }
        return moves
    }

    // Adds the answers that are due, nil if there's nothing new. Earlier answers never change.
    private static func progress(of play: TournamentPlay, facesRealPlayer: Bool, questions: [LiveQuestion],
                                 settings: DemoSettings, time: Date, now: Date) -> TournamentPlay? {
        guard play.finishedAt == nil, play.leftAt == nil else { return nil }
        var next = play
        // When the answers so far were done, with the pause after each one.
        var due = play.joinedAt.addingTimeInterval(play.seconds.reduce(0) { $0 + $1 + TournamentSchedule.feedback })
        while next.results.count < questions.count {
            let index = next.results.count
            let difficulty = questions[index].difficulty
            let answer = answer(player: play.uid, game: play.tournamentId, round: play.round, index: index,
                                difficulty: difficulty, timerSeconds: play.timerSeconds,
                                facesRealPlayer: facesRealPlayer, settings: settings)
            guard time >= due.addingTimeInterval(answer.seconds) else { break }
            due = due.addingTimeInterval(answer.seconds + TournamentSchedule.feedback)
            next.results.append(answer.isCorrect)
            next.seconds.append(answer.seconds)
            next.points += ScoringEngine.points(difficulty: difficulty, isCorrect: answer.isCorrect,
                                                secondsTaken: answer.seconds)
        }
        guard next.results.count > play.results.count else { return nil }
        if next.results.count >= questions.count { next.finishedAt = now }
        return next
    }
}

// Random numbers that are the same on every phone for the same text.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(_ seed: String) {
        // FNV-1a. Swift's own hashValue changes every time the app starts.
        state = seed.utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
    }

    mutating func next() -> UInt64 {
        // SplitMix64
        state &+= 0x9e37_79b9_7f4a_7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
        z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
        return z ^ (z >> 31)
    }
}

enum DemoError: LocalizedError {
    case alreadyStarted, full

    var errorDescription: String? {
        switch self {
        case .alreadyStarted: "It has already started."
        case .full: "There are no free places."
        }
    }
}

// Only the admin, or the host while Demo mode is on, can add them (see firestore.rules).
extension FirestoreRoomService {
    func addDemoPlayers(_ count: Int, to room: GameRoom) async throws {
        guard let latest = await self.room(withID: room.id), latest.status == .lobby else { throw DemoError.alreadyStarted }
        let taken = Set((latest.players + latest.removedPlayers).map(\.id))
        let names = DemoPlayers.newNames(min(count, latest.maxPlayers - latest.players.count), taken: taken)
        guard !names.isEmpty else { throw DemoError.full }

        let db = Firestore.firestore()
        let players = db.collection("rooms").document(room.id).collection("players")
        // They arrive in small groups, like real people. A room that starts by itself
        // gets them all at once, otherwise it would start with the first group.
        let group = latest.startMode == .autoWhenReady ? names.count : max(names.count / 8, 1)
        for start in stride(from: 0, to: names.count, by: group) {
            let batch = db.batch()
            for name in names[start..<min(start + group, names.count)] {
                batch.setData([
                    "nickname": name,
                    "level": Int.random(in: 2...9),
                    "isReady": true,
                    "score": 0,
                    "correctCount": 0,
                    "status": PlayerConnection.connected.rawValue,
                    "joinedAt": FieldValue.serverTimestamp()
                ], forDocument: players.document(DemoPlayers.id(for: name)))
            }
            try await batch.commit()
            try? await Task.sleep(for: .milliseconds(300))
        }
    }

    // Just the score, a demo player has nothing in answers.
    func answerAsDemo(playerID: String, questionIndex: Int, points: Int, isCorrect: Bool, in room: GameRoom) async {
        try? await Firestore.firestore().collection("rooms").document(room.id)
            .collection("players").document(playerID).updateData([
                "score": FieldValue.increment(Int64(points)),
                "correctCount": FieldValue.increment(Int64(isCorrect ? 1 : 0)),
                "answeredIndex": questionIndex
            ])
    }
}

extension FirestoreTournamentService {
    func addDemoPlayers(_ count: Int, to tournament: Tournament) async throws {
        let latest = await refresh(tournament)
        guard latest.canEdit, ServerClock.now < latest.startAt else { throw DemoError.alreadyStarted }
        let registered = await registrations(for: latest)
        let names = DemoPlayers.newNames(min(count, latest.maxPlayers - registered.count), taken: Set(registered.map(\.id)))
        guard !names.isEmpty else { throw DemoError.full }

        let db = Firestore.firestore()
        let event = db.collection("tournaments").document(tournament.id)
        let batch = db.batch()
        for name in names {
            batch.setData(["displayName": name, "registeredAt": FieldValue.serverTimestamp()],
                          forDocument: event.collection("registrations").document(DemoPlayers.id(for: name)))
        }
        // Tells the phones that someone has to answer for these players.
        batch.updateData(["hasDemoPlayers": true], forDocument: event)
        try await batch.commit()
    }

    // So nobody has to wait for the planned time.
    func startSoon(_ tournament: Tournament) async throws {
        let latest = await refresh(tournament)
        guard latest.canEdit, ServerClock.now < latest.startAt else { throw DemoError.alreadyStarted }
        let start = ServerClock.now.addingTimeInterval(DemoDirector.startDelay)
        try await Firestore.firestore().collection("tournaments").document(tournament.id)
            .updateData(["startAt": Timestamp(date: start)])
    }
}
