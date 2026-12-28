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

    // Saves run one after another, so two at the same time can't both add the xp.
    private static var lastSave: Task<[BadgeUnlock]?, Error>?

    // Returns the badges unlocked by this game, or nil if nothing was saved.
    @discardableResult
    func record(_ entry: HistoryEntry, event: GameEvent, countsForWeek: Bool) async -> [BadgeUnlock]? {
        try? await save(entry, event: event, countsForWeek: countsForWeek)
    }

    // Same, but throws if the save failed. nil means the game was already saved,
    // so opening the results screen again won't give the xp again.
    func save(_ entry: HistoryEntry, event: GameEvent, countsForWeek: Bool) async throws -> [BadgeUnlock]? {
        let previous = Self.lastSave
        // Its own task, so leaving the screen doesn't stop a save halfway.
        let task = Task {
            _ = try? await previous?.value
            return try await write(entry, event: event, countsForWeek: countsForWeek)
        }
        Self.lastSave = task
        return try await task.value
    }

    private func write(_ entry: HistoryEntry, event: GameEvent, countsForWeek: Bool) async throws -> [BadgeUnlock]? {
        let historyDoc = userRef.collection("history").document(entry.id)
        guard try await !historyDoc.getDocument().exists else { return nil }

        let before = try await loadState()
        let user = try await userRef.getDocument()
        let (after, unlocked) = BadgeEvaluator.apply(event, to: before)

        // One batch, so the history, badges and xp are saved together or not at all.
        let batch = userRef.firestore.batch()
        batch.setData(FirestoreProgressService.encode(entry), forDocument: historyDoc)
        for badge in BadgeID.allCases where after.count(badge) != before.count(badge) {
            batch.setData(["current": after.count(badge)], forDocument: badgesRef.document(badge.rawValue), merge: true)
        }
        batch.setData(["winStreak": after.winStreak, "categories": after.categories.map(\.rawValue)],
                      forDocument: stateRef)
        if let data = user.data(), entry.xp > 0 {
            batch.updateData(Self.xpFields(saved: data, adding: entry.xp, category: entry.category,
                                           countsForWeek: countsForWeek, week: Date.now.weekID),
                             forDocument: userRef)
        }
        try await batch.commit()

        for unlock in unlocked { await notify(unlock) }
        await notifyLevelUp(from: user.data()?["totalXP"] as? Int ?? 0, adding: entry.xp)
        await checkWeeklyChallenge()
        return unlocked
    }

    // MARK: Helpers

    // Throws if the badges can't be read, so they are never saved again from 0.
    private func loadState() async throws -> BadgeState {
        var state = BadgeState()
        for document in try await badgesRef.getDocuments(source: .server).documents {
            if let badge = BadgeID(rawValue: document.documentID) {
                state.counts[badge] = document.data()["current"] as? Int ?? 0
            }
        }
        let saved = try await stateRef.getDocument().data() ?? [:]
        state.winStreak = saved["winStreak"] as? Int ?? 0
        state.categories = Set((saved["categories"] as? [String] ?? []).compactMap(CategoryToken.init))
        return state
    }

    // Ranked xp also goes into weeklyXP and the category's xp for the leaderboards.
    // Practice xp doesn't.
    static func xpFields(saved: [String: Any], adding xp: Int, category: CategoryToken,
                         countsForWeek: Bool, week: String) -> [String: Any] {
        let total = (saved["totalXP"] as? Int ?? 0) + xp
        var fields: [String: Any] = ["totalXP": total, "level": LevelSystem.level(for: total)]
        if countsForWeek {
            fields["weeklyXP"] = weeklyXP(saved: saved["weeklyXP"] as? Int ?? 0,
                                          savedWeek: saved["weekId"] as? String, adding: xp, week: week)
            fields["weekId"] = week
            let categoryXP = (saved["categoryXP"] as? [String: Any])?[category.rawValue] as? Int ?? 0
            fields["categoryXP.\(category.rawValue)"] = categoryXP + xp
        }
        return fields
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
        guard let history = try? await FirestoreProgressService().history() else { return }
        let challenge = BadgeEvaluator.weeklyChallenge(weekID: week, history: history)
        guard challenge.isComplete else { return }
        let reward = BadgeEvaluator.WeeklyChallenge.rewardXP
        let total = (data["totalXP"] as? Int ?? 0) + reward
        try? await userRef.updateData(["challengeWeek": week, "totalXP": total, "level": LevelSystem.level(for: total)])
        await NotificationSender.send(to: userRef.documentID, icon: "flag.checkered",
                                      title: "Weekly challenge complete",
                                      body: "\(challenge.title) · +\(reward) XP")
        await notifyLevelUp(from: total - reward, adding: reward)
    }

    // One notification for each level passed, so no reward is missed.
    static func levelsReached(from old: Int, adding xp: Int) -> [LevelReward] {
        LevelReward.allCases.filter { $0.xpNeeded > old && $0.xpNeeded <= old + xp }
    }

    private func notifyLevelUp(from old: Int, adding xp: Int) async {
        for reward in Self.levelsReached(from: old, adding: xp) {
            await NotificationSender.send(to: userRef.documentID, icon: reward.icon,
                                          title: "Level \(reward.level): \(reward.title)",
                                          body: "Unlocked: \(reward.unlockTitle). \(reward.unlockDetail)")
        }
    }

    private func notify(_ unlock: BadgeUnlock) async {
        let tier = BadgeEvaluator.hasTiers(unlock.badge) ? "\(unlock.tier.title) " : ""
        await NotificationSender.send(to: userRef.documentID, icon: unlock.badge.icon,
                                      title: "\(tier)\(unlock.badge.title) unlocked",
                                      body: unlock.badge.requirement)
    }
}
