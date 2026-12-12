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

    // How many of each badge you need. Same targets as the sample data.
    static let targets: [BadgeID: Int] = [
        .firstWin: 1, .quickThinker: 5, .curiousMind: 5, .tenWins: 10,
        .perfectRound: 1, .onARoll: 3, .memoryMaster: 1, .wordWizard: 5,
        .logicExpert: 10, .explorer: 5, .comeback: 1, .campusChampion: 1
    ]

    // MARK: Reading

    func badges() async -> [BadgeProgress] {
        guard isFirebaseReady, let userRef else { return await MockProgressService.shared.badges() }
        let snapshot = try? await userRef.collection("badges").getDocuments()
        var saved: [String: Int] = [:]
        for document in snapshot?.documents ?? [] {
            saved[document.documentID] = document.data()["current"] as? Int ?? 0
        }
        // Badges with no doc yet are just at 0.
        return BadgeID.allCases.map { badge in
            BadgeProgress(badge: badge, current: saved[badge.rawValue] ?? 0, target: Self.targets[badge] ?? 1)
        }
    }

    func history() async -> [HistoryEntry] {
        guard isFirebaseReady, let userRef else { return await MockProgressService.shared.history() }
        let snapshot = try? await userRef.collection("history")
            .order(by: "date", descending: true)
            .limit(to: 50)
            .getDocuments()
        return (snapshot?.documents ?? []).compactMap { Self.decode($0.data(), id: $0.documentID) }
    }

    // Worked out from the last 7 days of history. Practice games don't count as wins.
    func weekSummary() async -> WeekSummary {
        guard isFirebaseReady else { return await MockProgressService.shared.weekSummary() }
        let weekAgo = Date.now.addingTimeInterval(-7 * 24 * 3600)
        let week = await history().filter { $0.date >= weekAgo }
        let ranked = week.filter { !$0.mode.isPractice }
        let wins = ranked.filter { $0.placement.hasPrefix("1st") }.count
        let correct = week.reduce(0) { $0 + $1.correct }
        let total = week.reduce(0) { $0 + $1.total }
        return WeekSummary(matches: week.count,
                           winRate: ranked.isEmpty ? 0 : Int((Double(wins) / Double(ranked.count) * 100).rounded()),
                           accuracy: total == 0 ? 0 : Int((Double(correct) / Double(total) * 100).rounded()))
    }

    // MARK: Saving

    func saveBotMatch(_ result: BotMatchResult, category: CategoryToken) async {
        guard isFirebaseReady, let userRef else {
            return await MockProgressService.shared.saveBotMatch(result, category: category)
        }
        let entry = HistoryEntry(id: UUID().uuidString, title: "Atlas bot", mode: .bot,
                                 category: category, placement: "Practice",
                                 points: result.playerScore, correct: result.correct,
                                 total: result.total, xp: result.xpEarned, date: .now)
        let batch = db.batch()
        batch.setData(Self.encode(entry), forDocument: userRef.collection("history").document(entry.id))

        // Badges a practice match can move forward.
        let badges = userRef.collection("badges")
        batch.setData(["current": FieldValue.increment(Int64(1))],
                      forDocument: badges.document(BadgeID.curiousMind.rawValue), merge: true)
        if result.total > 0 && result.correct == result.total {
            batch.setData(["current": 1], forDocument: badges.document(BadgeID.perfectRound.rawValue), merge: true)
        }
        if category == .reasoning && result.finalDifficulty == .hard {
            batch.setData(["current": FieldValue.increment(Int64(1))],
                          forDocument: badges.document(BadgeID.logicExpert.rawValue), merge: true)
        }
        try? await batch.commit()
        await addXP(result.xpEarned, to: userRef)
    }

    // Practice xp goes into totalXP and the level, not weeklyXP, so the weekly rank doesn't change.
    private func addXP(_ xp: Int, to userRef: DocumentReference) async {
        let total = (try? await userRef.getDocument().data()?["totalXP"] as? Int) ?? 0
        let newTotal = total + xp
        try? await userRef.updateData(["totalXP": newTotal, "level": LevelSystem.level(for: newTotal)])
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
                            standings: standings)
    }
}
