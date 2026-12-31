//
//  AgeAndRoomXPTests.swift
//  MindArenaTests
//

import Foundation
import Testing
@testable import MindArena

@MainActor
struct AgeAndRoomXPTests {
    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day, hour: 9)))
    }

    // MARK: Age

    @Test func ninthBirthdayIsTheFirstDayAllowed() throws {
        let born = try day(2017, 12, 30)
        #expect(!AgeRule.isOldEnough(born, today: try day(2026, 12, 29)))
        #expect(AgeRule.isOldEnough(born, today: try day(2026, 12, 30)))
    }

    @Test func noDateIsNotOldEnough() {
        #expect(!AgeRule.isOldEnough(nil))
    }

    @Test func ageRangeComesFromTheAge() {
        #expect(AgeRange(age: 9) == .a9to13)
        #expect(AgeRange(age: 13) == .a9to13)
        #expect(AgeRange(age: 14) == .a14to17)
        #expect(AgeRange(age: 18) == .a18to24)
        #expect(AgeRange(age: 64) == .a64plus)
    }

    @Test func tooYoungCannotSignUp() async {
        let store = SessionStore(auth: MockAuthService())
        await store.signUp(displayName: "Sam", email: "sam@test.com", password: "12345678", birthDate: .now)
        #expect(store.currentUser == nil)
        #expect(store.authErrorMessage == AuthError.tooYoung.errorDescription)
    }

    // MARK: Room XP

    @Test func privateRoomsGiveMuchLess() {
        // 10 right answers and 1st place is 230 in a public room.
        #expect(XPEngine.room(correct: 10, placement: 1, isPrivate: false, gamesTogether: 0) == 230)
        #expect(XPEngine.room(correct: 10, placement: 1, isPrivate: true, gamesTogether: 0) == 28)
        #expect(XPEngine.room(correct: 0, placement: 1, isPrivate: true, gamesTogether: 0) == 0)
    }

    @Test func sixthGameTogetherGivesNothing() {
        #expect(XPEngine.room(correct: 5, placement: 1, isPrivate: false, gamesTogether: 4) > 0)
        #expect(XPEngine.room(correct: 5, placement: 1, isPrivate: false, gamesTogether: 5) == 0)
        #expect(XPEngine.room(correct: 5, placement: 1, isPrivate: true, gamesTogether: 5) == 0)
    }

    // MARK: Replays

    @Test func replaysGiveLessUntilTheMinimum() {
        let xp = (0...5).map {
            XPEngine.room(correct: 10, placement: 1, isPrivate: false, gamesTogether: 0, timesPlayed: $0)
        }
        #expect(xp == [230, 115, 58, 23, 23, 23])
    }

    @Test func replaysAlsoLowerPrivateRooms() {
        #expect(XPEngine.room(correct: 10, placement: 1, isPrivate: true, gamesTogether: 0, timesPlayed: 1) == 14)
        #expect(XPEngine.room(correct: 1, placement: 4, isPrivate: true, gamesTogether: 0, timesPlayed: 9) == 1)
        #expect(XPEngine.room(correct: 0, placement: 1, isPrivate: false, gamesTogether: 0, timesPlayed: 9) == 0)
    }

    @Test func onlyReplaysHaveANote() {
        #expect(XPEngine.replayNote(timesPlayed: 0) == nil)
        #expect(XPEngine.replayNote(timesPlayed: 1)?.contains("50%") == true)
    }

    @Test func gamesTogetherCountsTheMostRepeatedPlayer() {
        let recent = [["a", "b"], ["a"], ["a", "c"], ["b"]]
        #expect(XPEngine.gamesTogether(with: ["a", "b"], in: recent) == 3)
        #expect(XPEngine.gamesTogether(with: ["c", "new"], in: recent) == 1)
        #expect(XPEngine.gamesTogether(with: ["new"], in: recent) == 0)
        #expect(XPEngine.gamesTogether(with: [], in: recent) == 0)
    }
}
