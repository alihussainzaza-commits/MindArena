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
    }

    @Test func avatarColourNeedsLevelFive() {
        var player = user(level: 4)
        player.prefs.avatarColor = .memory
        #expect(player.avatarTint == Color.ma.primary)
        player.level = 5
        #expect(player.avatarTint == Color.ma.memory)
    }

    // MARK: Friend rooms

    @Test func friendRoomsNeedLevelThree() {
        #expect(FriendRoom.allowed(RoomSettings(), atLevel: 2) == nil)
        #expect(FriendRoom.playerLimits(atLevel: 3) == [2, 4])
        #expect(FriendRoom.playerLimits(atLevel: 6).last == 8)
    }

    @Test func lockedRoomRulesGoBackToNormal() throws {
        var settings = RoomSettings()
        settings.playerLimit = 16
        settings.timerSeconds = 60
        settings.hostPlays = false
        settings.quiz = SeedData.quizzes[0]

        let early = try #require(FriendRoom.allowed(settings, atLevel: 3))
        #expect(early.playerLimit == 4)
        #expect(early.timerSeconds == 20)
        #expect(early.isFriendly)
        #expect(early.hostPlays)
        #expect(early.quiz?.isRandomMix == true)

        let later = try #require(FriendRoom.allowed(settings, atLevel: 9))
        #expect(later.playerLimit == 8)
        #expect(later.timerSeconds == 60)
        #expect(later.quiz == SeedData.quizzes[0])
        #expect(later.isFriendly)
    }

    @Test(arguments: RoomVisibility.allCases)
    func friendRoomCanBePublicOrPrivate(visibility: RoomVisibility) async throws {
        let model = HostRoomSettingsViewModel(service: MockRoomService())
        model.settings.name = "Friends"
        model.settings.visibility = visibility
        let room = try #require(await model.create(hostName: "Test", friendLevel: 3))
        #expect(room.visibility == visibility)
        // Never XP, also when everyone can join.
        #expect(room.isFriendly)
    }

    @Test func hostRoomIsNotFriendly() async throws {
        let model = HostRoomSettingsViewModel(service: MockRoomService())
        model.settings.name = "Class quiz"
        #expect(try #require(await model.create(hostName: "Maya")).isFriendly == false)
    }

    // Rooms saved before this was added don't have the field.
    @Test func friendlyIsSavedWithTheRoom() throws {
        var room = SeedData.rooms[0]
        room.isFriendly = true
        var data = FirestoreRoomService.encode(room)
        #expect(FirestoreRoomService.decodeRoom(data, id: room.id)?.isFriendly == true)
        data["isFriendly"] = nil
        #expect(FirestoreRoomService.decodeRoom(data, id: room.id)?.isFriendly == false)
    }

    // The model checks the level too, not only the button.
    @Test func roomIsNotCreatedBelowTheLevel() async {
        let model = HostRoomSettingsViewModel(service: MockRoomService())
        model.settings.name = "Friends"
        #expect(await model.create(hostName: "Test", friendLevel: 2) == nil)
        #expect(model.errorMessage != nil)
        #expect(await model.create(hostName: "Test", friendLevel: 3) != nil)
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
