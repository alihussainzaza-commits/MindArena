//
//  FirestoreProgressService.swift
//  MindArena
//
//  Created by Mohamed Naeem on 12/12/2026.
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

// Badges and match history saved under the signed-in user:
// users/{uid}/history/{id} and users/{uid}/badges/{badgeId}.
struct FirestoreProgressService: ProgressServiceProtocol {
    // Previews have Firebase set up but nobody signed in, so they use samples.
    private var isFirebaseReady: Bool { FirebaseApp.app() != nil && Auth.auth().currentUser != nil }
    private var db: Firestore { Firestore.firestore() }

    private var userRef: DocumentReference? {
        guard let uid = Auth.auth().currentUser?.uid else { return nil }
        return db.collection("users").document(uid)
    }

    // MARK: Reading

    func badges() async throws -> [BadgeProgress] {
        guard isFirebaseReady, let userRef else { return await MockProgressService.shared.badges() }
        var saved: [String: Int] = [:]
        for document in try await load(userRef.collection("badges")) {
            saved[document.documentID] = document.data()["current"] as? Int ?? 0
        }
        // Badges with no doc yet are just at 0.
        return BadgeID.allCases.map { badge in
            BadgeProgress(badge: badge, current: saved[badge.rawValue] ?? 0, target: BadgeEvaluator.target(for: badge))
        }
    }

    func history() async throws -> [HistoryEntry] {
        guard isFirebaseReady, let userRef else { return await MockProgressService.shared.history() }
        let latest = userRef.collection("history")
            .order(by: "date", descending: true)
            .limit(to: 50)
        return try await load(latest).compactMap { Self.decode($0.data(), id: $0.documentID) }
    }

    func weekHistory() async throws -> [HistoryEntry] {
        guard isFirebaseReady, let userRef else { return try await MockProgressService.shared.weekHistory() }
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        let start = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        // A new week has no games yet, so an empty answer is fine here.
        let snapshot = try await userRef.collection("history")
            .whereField("date", isGreaterThanOrEqualTo: Timestamp(date: start))
            .getDocuments()
        return snapshot.documents.compactMap { Self.decode($0.data(), id: $0.documentID) }
    }

    // Offline, Firestore answers with an empty list instead of an error.
    private func load(_ query: Query) async throws -> [QueryDocumentSnapshot] {
        let snapshot = try await query.getDocuments()
        if snapshot.documents.isEmpty && snapshot.metadata.isFromCache { throw URLError(.notConnectedToInternet) }
        return snapshot.documents
    }

    // MARK: Saving

    func saveBotMatch(_ result: BotMatchResult, category: CategoryToken) async throws -> [BadgeUnlock] {
        guard isFirebaseReady, let userRef else {
            return try await MockProgressService.shared.saveBotMatch(result, category: category)
        }
        let entry = HistoryEntry(id: result.id, title: "Atlas bot", mode: .bot,
                                 category: category, placement: "Practice",
                                 points: result.playerScore, correct: result.correct,
                                 total: result.total, xp: result.xpEarned, date: .now)
        let event = GameEvent(mode: .bot, category: category, correct: result.correct, total: result.total,
                              quickCorrect: result.quickCorrect, finalDifficulty: result.finalDifficulty)
        // Practice xp stays out of weeklyXP, so the weekly rank doesn't change.
        return try await GameRecorder(userRef: userRef).save(entry, event: event, countsForWeek: false) ?? []
    }

    // Saves a multiplayer or tournament match once, using the room id, so coming
    // back to the results screen doesn't save it again.
    func saveRoomMatch(_ result: MatchResult, room: GameRoom) async -> [BadgeUnlock]? {
        guard isFirebaseReady, let userRef, let me = result.standings.first(where: \.isCurrentUser) else { return nil }
        let isTournament = !room.tournamentId.isEmpty
        let outcome = MatchOutcome(result.standings)
        let placement = switch outcome {
        case .won: "1st of \(result.standings.count)"
        case .draw: "Draw · \(result.standings.count) players"
        case .lost: me.place == 1 ? "No points" : "\(Self.ordinal(me.place)) of \(result.standings.count)"
        }
        let entry = HistoryEntry(id: room.id, title: room.quizTitle,
                                 mode: isTournament ? .tournament : .multiplayer, category: room.category,
                                 placement: placement,
                                 points: result.points, correct: result.correct, total: result.total,
                                 xp: result.xpEarned, date: ServerClock.now, standings: result.standings,
                                 playerIDs: result.standings.filter { !$0.isCurrentUser }.map(\.id),
                                 quizID: room.quizId)
        let answers = await roomAnswers(room)
        var event = GameEvent(mode: entry.mode, category: room.category, correct: result.correct,
                              total: result.total)
        // A draw isn't a win or a loss, so it doesn't stop a winning streak.
        event.placement = switch outcome {
        case .won: 1
        case .draw: nil
        case .lost: max(me.place, 2)
        }
        event.quickCorrect = answers.filter { $0.uid == userRef.documentID && $0.isCorrect && $0.ms < 10_000 }.count
        event.wasBehindAtHalf = Self.wasBehind(userRef.documentID, at: room.questionCount / 2, in: answers)
        return await GameRecorder(userRef: userRef).record(entry, event: event, countsForWeek: true)
    }

    // The final is decided on the host's phone, so the champion's phone picks up
    // the 500 xp and badge here. Returns the xp so the level card can update.
    @discardableResult
    func claimChampionRewards() async -> Int {
        guard isFirebaseReady, let userRef else { return 0 }
        let won = (try? await db.collection("tournaments")
            .whereField("championId", isEqualTo: userRef.documentID).getDocuments())?.documents ?? []
        var claimed = 0
        for document in won {
            let data = document.data()
            let category = (data["category"] as? String).flatMap(CategoryToken.init) ?? .general
            let entry = HistoryEntry(id: "champion-\(document.documentID)",
                                     title: "Champion · \(data["name"] as? String ?? "Tournament")",
                                     mode: .tournament, category: category, placement: "1st · Champion",
                                     points: 0, correct: 0, total: 0, xp: XPEngine.championBonus, date: .now)
            var event = GameEvent(mode: .tournament, category: category, correct: 0, total: 0)
            event.isChampion = true
            // nil means it was already claimed before.
            if await GameRecorder(userRef: userRef).record(entry, event: event, countsForWeek: true) != nil {
                claimed += XPEngine.championBonus
            }
        }
        return claimed
    }

    func totalXP() async -> Int? {
        guard isFirebaseReady, let userRef else { return nil }
        return try? await userRef.getDocument(source: .server).data()?["totalXP"] as? Int
    }

    // MARK: Room answers

    private struct RoomAnswer {
        let uid: String
        let index: Int
        let isCorrect: Bool
        let points: Int
        let ms: Int
    }

    private func roomAnswers(_ room: GameRoom) async -> [RoomAnswer] {
        let snapshot = try? await db.collection("rooms").document(room.id).collection("answers").getDocuments()
        return (snapshot?.documents ?? []).compactMap { document in
            let data = document.data()
            guard let uid = data["uid"] as? String, let index = data["questionIndex"] as? Int else { return nil }
            return RoomAnswer(uid: uid, index: index, isCorrect: data["isCorrect"] as? Bool ?? false,
                              points: data["points"] as? Int ?? 0, ms: data["timeTakenMs"] as? Int ?? .max)
        }
    }

    // True if someone had more points than this player after the first half of the questions.
    private static func wasBehind(_ uid: String, at half: Int, in answers: [RoomAnswer]) -> Bool {
        guard half > 0 else { return false }
        var scores: [String: Int] = [:]
        for answer in answers where answer.index < half {
            scores[answer.uid, default: 0] += answer.points
        }
        let mine = scores[uid] ?? 0
        return scores.contains { $0.key != uid && $0.value > mine }
    }

    static func ordinal(_ place: Int) -> String {
        switch place % 100 {
        case 11, 12, 13: return "\(place)th"
        default:
            switch place % 10 {
            case 1: return "\(place)st"
            case 2: return "\(place)nd"
            case 3: return "\(place)rd"
            default: return "\(place)th"
            }
        }
    }

    // MARK: Firestore mapping

    static func encode(_ entry: HistoryEntry) -> [String: Any] {
        [
            "title": entry.title,
            "mode": entry.mode.rawValue,
            "category": entry.category.rawValue,
            "placement": entry.placement,
            "points": entry.points,
            "correct": entry.correct,
            "total": entry.total,
            "xp": entry.xp,
            "date": Timestamp(date: entry.date),
            "isPersonalBest": entry.isPersonalBest,
            "playerIDs": entry.playerIDs,
            "quizID": entry.quizID,
            "standings": entry.standings.map {
                ["place": $0.place, "name": $0.name, "points": $0.points, "isCurrentUser": $0.isCurrentUser]
            }
        ]
    }

    private static func decode(_ data: [String: Any], id: String) -> HistoryEntry? {
        guard let title = data["title"] as? String,
              let mode = (data["mode"] as? String).flatMap(HistoryMode.init) else { return nil }
        let standings = (data["standings"] as? [[String: Any]] ?? []).enumerated().map { index, row in
            MatchStanding(id: "\(id)-\(index)", place: row["place"] as? Int ?? index + 1,
                          name: row["name"] as? String ?? "Player",
                          points: row["points"] as? Int ?? 0,
                          isCurrentUser: row["isCurrentUser"] as? Bool ?? false)
        }
        return HistoryEntry(id: id, title: title, mode: mode,
                            category: (data["category"] as? String).flatMap(CategoryToken.init) ?? .general,
                            placement: data["placement"] as? String ?? "",
                            points: data["points"] as? Int ?? 0,
                            correct: data["correct"] as? Int ?? 0,
                            total: data["total"] as? Int ?? 0,
                            xp: data["xp"] as? Int ?? 0,
                            date: (data["date"] as? Timestamp)?.dateValue() ?? .now,
                            isPersonalBest: data["isPersonalBest"] as? Bool ?? false,
                            standings: standings,
                            playerIDs: data["playerIDs"] as? [String] ?? [],
                            quizID: data["quizID"] as? String ?? "")
    }
}
