//
//  GameRecorder.swift
//  MindArena
//
//  Created by Mohamed Naeem on 15/12/2026.
//

import Foundation
import FirebaseFirestore

// Saves one finished game for the signed-in user: the history entry, the badges
// (worked out by BadgeEvaluator), the xp and the weekly challenge.
// Every mode uses this so the badges follow the same rules everywhere.
struct GameRecorder {
    let userRef: DocumentReference

    private var badgesRef: CollectionReference { userRef.collection("badges") }
    // Win streak and played categories, which the badge docs can't hold.
    private var stateRef: DocumentReference { userRef.collection("progress").document("badgeState") }

    // Returns the badges unlocked by this game, or nil if nothing was saved.
    // Saving the same id twice does nothing, so opening the results screen
    // again won't give the xp again.
    @discardableResult
    func record(_ entry: HistoryEntry, event: GameEvent, countsForWeek: Bool) async -> [BadgeUnlock]? {
        let historyDoc = userRef.collection("history").document(entry.id)
        guard let existing = try? await historyDoc.getDocument(), !existing.exists else { return nil }

        let before = await loadState()
        let (after, unlocked) = BadgeEvaluator.apply(event, to: before)

        let batch = userRef.firestore.batch()
        batch.setData(FirestoreProgressService.encode(entry), forDocument: historyDoc)
        for badge in BadgeID.allCases where after.count(badge) != before.count(badge) {
            batch.setData(["current": after.count(badge)], forDocument: badgesRef.document(badge.rawValue), merge: true)
        }
        batch.setData(["winStreak": after.winStreak, "categories": after.categories.map(\.rawValue)],
                      forDocument: stateRef)
        do {
            try await batch.commit()
        } catch {
            return nil
        }

        await addXP(entry.xp, category: entry.category, countsForWeek: countsForWeek)
        await checkWeeklyChallenge()
        for unlock in unlocked { await notify(unlock) }
        return unlocked
    }

    // MARK: Helpers

    private func loadState() async -> BadgeState {
        var state = BadgeState()
        for document in (try? await badgesRef.getDocuments())?.documents ?? [] {
            if let badge = BadgeID(rawValue: document.documentID) {
                state.counts[badge] = document.data()["current"] as? Int ?? 0
            }
        }
        let saved = (try? await stateRef.getDocument())?.data() ?? [:]
        state.winStreak = saved["winStreak"] as? Int ?? 0
        state.categories = Set((saved["categories"] as? [String] ?? []).compactMap(CategoryToken.init))
        return state
    }

    // Ranked xp also goes into weeklyXP and the category's xp for the leaderboards.
    // Practice xp doesn't.
    private func addXP(_ xp: Int, category: CategoryToken, countsForWeek: Bool) async {
        guard xp > 0 else { return }
        let data = (try? await userRef.getDocument())?.data() ?? [:]
        let total = (data["totalXP"] as? Int ?? 0) + xp
        var update: [String: Any] = ["totalXP": total, "level": LevelSystem.level(for: total)]
        if countsForWeek {
            let week = Date.now.weekID
            update["weeklyXP"] = Self.weeklyXP(saved: data["weeklyXP"] as? Int ?? 0,
                                               savedWeek: data["weekId"] as? String, adding: xp, week: week)
            update["weekId"] = week
            update["categoryXP.\(category.rawValue)"] = FieldValue.increment(Int64(xp))
        }
        try? await userRef.updateData(update)
    }

    // The first ranked game of a new week starts again from 0. That's the weekly reset.
    static func weeklyXP(saved: Int, savedWeek: String?, adding xp: Int, week: String) -> Int {
        (savedWeek == week ? saved : 0) + xp
    }

    // Gives the challenge reward once per week, the first time it's complete.
    private func checkWeeklyChallenge() async {
        let week = Date.now.weekID
        let data = (try? await userRef.getDocument())?.data() ?? [:]
        guard data["challengeWeek"] as? String != week else { return }
        let challenge = BadgeEvaluator.weeklyChallenge(weekID: week, history: await FirestoreProgressService().history())
        guard challenge.isComplete else { return }
        let reward = BadgeEvaluator.WeeklyChallenge.rewardXP
        let total = (data["totalXP"] as? Int ?? 0) + reward
        try? await userRef.updateData(["challengeWeek": week, "totalXP": total, "level": LevelSystem.level(for: total)])
        await NotificationSender.send(to: userRef.documentID, icon: "flag.checkered",
                                      title: "Weekly challenge complete",
                                      body: "\(challenge.title) · +\(reward) XP")
    }

    private func notify(_ unlock: BadgeUnlock) async {
        let tier = BadgeEvaluator.hasTiers(unlock.badge) ? "\(unlock.tier.title) " : ""
        await NotificationSender.send(to: userRef.documentID, icon: unlock.badge.icon,
                                      title: "\(tier)\(unlock.badge.title) unlocked",
                                      body: unlock.badge.requirement)
    }
}
