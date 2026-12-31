//
//  LevelTests.swift
//  MindArenaTests
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import Foundation
import SwiftUI
import Testing
@testable import MindArena

@MainActor
struct LevelTests {
    private func user(level: Int, role: UserRole = .player) -> AppUser {
        var user = AppUser(id: "u", displayName: "Test", email: "", role: role)
        user.level = level
        return user
    }

    private func session(xp: Int) -> SessionStore {
        let store = SessionStore(defaults: UserDefaults(suiteName: "LevelTests")!)
        var player = user(level: LevelSystem.level(for: xp))
        player.totalXP = xp
        store.debugSignIn(as: player)
        return store
    }

    // MARK: Titles and badges

    @Test func everyLevelHasItsOwnTitleBadgeAndUnlock() {
        let rewards = LevelReward.allCases
        #expect(rewards.count == LevelSystem.thresholds.count)
        #expect(Set(rewards.map(\.title)).count == rewards.count)
        #expect(Set(rewards.map(\.icon)).count == rewards.count)
        #expect(Set(rewards.map(\.unlockTitle)).count == rewards.count)
    }

    @Test(arguments: [(0, 1), (99, 1), (100, 2), (299, 2), (300, 3), (8199, 11), (8200, 12), (50_000, 12)])
    func levelFollowsXP(xp: Int, level: Int) {
        #expect(LevelSystem.level(for: xp) == level)
    }

    @Test func titleOutsideTheTableIsTheClosestOne() {
        #expect(LevelSystem.title(forLevel: 0) == LevelReward.newcomer.title)
        #expect(LevelSystem.title(forLevel: 40) == LevelReward.arenaMaster.title)
    }

    // MARK: Unlocks

    @Test(arguments: LevelReward.allCases)
    func nothingUnlocksEarly(reward: LevelReward) {
        #expect(!user(level: reward.level - 1).has(reward))
        #expect(user(level: reward.level).has(reward))
        #expect(user(level: 1, role: .admin).has(reward))
    }

    @Test func backgroundsNeedTheirLevel() {
        #expect(AppBackground.plain.isUnlocked(for: user(level: 1)))
        #expect(!AppBackground.ocean.isUnlocked(for: user(level: 6)))
        #expect(AppBackground.ocean.isUnlocked(for: user(level: 7)))
        #expect(!AppBackground.sunset.isUnlocked(for: user(level: 2)))
        #expect(AppBackground.sunset.isUnlocked(for: user(level: 3)))
        #expect(!AppBackground.gold.isUnlocked(for: user(level: 8)))
        #expect(AppBackground.gold.isUnlocked(for: user(level: 9)))
    }

    // Saved backgrounds keep their number, so nobody's choice changes.
    @Test func savedBackgroundsKeepTheirNumber() {
        #expect(AppBackground(rawValue: 2) == .ocean)
        #expect(AppBackground(rawValue: 5) == .plain)
        #expect(Set(AppBackground.allCases.map(\.rawValue)) == Set(0..<AppBackground.allCases.count))
    }

    @Test func avatarColourNeedsLevelFive() {
        var player = user(level: 4)
        player.prefs.avatarColor = .memory
        #expect(player.avatarTint == Color.ma.primary)
        player.level = 5
        #expect(player.avatarTint == Color.ma.memory)
    }

    // MARK: Friend rooms

    @Test func friendRoomsHoldUpToEight() {
        #expect(FriendRoom.playerLimits == [2, 4, 6, 8])
    }

    @Test func friendRoomKeepsThePlayersRules() {
        var settings = RoomSettings()
        settings.playerLimit = 16
        settings.timerSeconds = 60
        settings.visibility = .public
        settings.hostPlays = false
        settings.quiz = SeedData.quizzes[0]

        let allowed = FriendRoom.allowed(settings)
        #expect(allowed.playerLimit == 8)
        #expect(allowed.hostPlays)
        // Players choose the quiz, timer and visibility themselves.
        #expect(allowed.timerSeconds == 60)
        #expect(allowed.quiz == SeedData.quizzes[0])
        #expect(allowed.visibility == .public)
    }

    // Any level can open their own room.
    @Test func roomIsCreatedAtAnyLevel() async {
        let model = HostRoomSettingsViewModel(service: MockRoomService())
        model.settings.name = "Friends"
        model.settings.visibility = .private
        #expect(await model.create(hostName: "Test", isFriendRoom: true)?.visibility == .private)
        #expect(model.errorMessage == nil)
    }

    // MARK: Level up

    @Test func reachingALevelIsShownOnce() {
        let store = session(xp: 280)
        store.addXP(10)
        #expect(store.newLevel == nil)
        store.addXP(10)
        #expect(store.newLevel == .quickLearner)
        store.closeNewLevel()
        store.addXP(10)
        #expect(store.newLevel == nil)
    }

    @Test func bigPrizeNotifiesEveryLevelPassed() {
        #expect(GameRecorder.levelsReached(from: 50, adding: 500) == [.rookie, .quickLearner])
        #expect(GameRecorder.levelsReached(from: 100, adding: 50).isEmpty)
    }

    // MARK: New ways to play

    @Test func marathonAndSpeedRound() {
        #expect(QuizSummary.marathon(.memory).questionCount == 20)
        #expect(QuizSummary.speedRound(.memory).timePerQuestion == QuizSummary.randomMix(.memory).timePerQuestion / 2)
        for category in CategoryToken.allCases {
            #expect(QuestionBank.questions(in: category).count >= 20)
        }
    }
}
