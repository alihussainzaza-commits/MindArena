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

        var entry = entry
        entry.isPersonalBest = await isPersonalBest(entry)
        let before = try await loadState()
        let user = try await userRef.getDocument()
        let (after, unlocked) = BadgeEvaluator.apply(event, to: before)

        // One batch, so the history, badges and xp are saved together or not at all.
        let batch = userRef.firestore.batch()
        batch.setData(FirestoreProgressService.encode(entry), forDocument: historyDoc)
        for badge in BadgeID.allCases where after.count(badge) != before.count(badge) {
            batch.setData(["current": after.count(badge)], forDocument: badgesRef.document(badge.rawValue), merge: true)
        }
        let games = Dictionary(uniqueKeysWithValues: after.categoryGames.map { ($0.key.rawValue, $0.value) })
        batch.setData(["winStreak": after.winStreak, "categoryGames": games], forDocument: stateRef)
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

    // How many times the player finished this quiz before, in rooms and alone.
    // A random mix has new questions each time, so it never counts as a replay.
    func timesPlayed(quizID: String, except gameID: String) async -> Int {
        guard !quizID.isEmpty, !QuizSummary.isRandomMix(quizID) else { return 0 }
        let games = try? await userRef.collection("history").whereField("quizID", isEqualTo: quizID).getDocuments()
        return (games?.documents ?? []).count { $0.documentID != gameID }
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
        state.categoryGames = Self.categoryGames(saved)
        return state
    }

    // Before the tiers only the names of the categories were saved, so those count as one game.
    static func categoryGames(_ saved: [String: Any]) -> [CategoryToken: Int] {
        var games: [CategoryToken: Int] = [:]
        for name in saved["categories"] as? [String] ?? [] {
            if let category = CategoryToken(rawValue: name) { games[category] = 1 }
        }
        for (name, count) in saved["categoryGames"] as? [String: Int] ?? [:] {
            if let category = CategoryToken(rawValue: name) { games[category] = count }
        }
        return games
    }

    // More points than in every earlier game of the same kind and category.
    private func isPersonalBest(_ entry: HistoryEntry) async -> Bool {
        let earlier = try? await userRef.collection("history")
            .whereField("mode", isEqualTo: entry.mode.rawValue)
            .whereField("category", isEqualTo: entry.category.rawValue)
            .getDocuments()
        return Self.isBest(entry.points, earlier: (earlier?.documents ?? []).map { $0.data()["points"] as? Int ?? 0 })
    }

    // The first game isn't a record yet.
    static func isBest(_ points: Int, earlier: [Int]) -> Bool {
        guard let best = earlier.max() else { return false }
        return points > best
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

    // Gives the reward of each weekly challenge once, the first time it's complete,
    // and a bonus when all four are done. The ids already paid are saved on the profile.
    private func checkWeeklyChallenge() async {
        let week = Date.now.weekID
        guard let data = (try? await userRef.getDocument())?.data(),
              let history = try? await FirestoreProgressService().weekHistory() else { return }
        let challenges = WeeklyChallenges.challenges(weekID: week, history: history)
        var claimed = Self.claimedChallenges(saved: data, week: week)
        var total = data["totalXP"] as? Int ?? 0

        var rewards = challenges.filter { $0.isComplete && !claimed.contains($0.id) }
            .map { (id: $0.id, xp: $0.rewardXP, title: "Weekly challenge complete", body: $0.title) }
        if challenges.allSatisfy(\.isComplete) && !claimed.contains(WeeklyChallenges.sweepID) {
            rewards.append((id: WeeklyChallenges.sweepID, xp: WeeklyChallenges.sweepBonusXP,
                            title: "All weekly challenges done", body: "Clean sweep bonus"))
        }
        // One save per reward, so a single save never adds more xp than the rules allow.
        for reward in rewards {
            claimed.append(reward.id)
            let before = total
            total += reward.xp
            do {
                try await userRef.updateData(["challengeWeek": week, "challengesClaimed": claimed,
                                              "totalXP": total, "level": LevelSystem.level(for: total)])
            } catch { return }
            await NotificationSender.send(to: userRef.documentID, icon: "flag.checkered",
                                          title: reward.title, body: "\(reward.body) · +\(reward.xp) XP")
            await notifyLevelUp(from: before, adding: reward.xp)
        }
    }

    // The challenges already paid this week. A new week starts with none.
    static func claimedChallenges(saved: [String: Any], week: String) -> [String] {
        guard saved["challengeWeek"] as? String == week else { return [] }
        return saved["challengesClaimed"] as? [String] ?? []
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
        await NotificationSender.send(to: userRef.documentID, icon: unlock.badge.icon,
                                      title: "\(unlock.tier.title) \(unlock.badge.title) unlocked",
                                      body: unlock.badge.requirement)
    }
}
