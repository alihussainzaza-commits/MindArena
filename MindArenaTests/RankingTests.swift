//
//  RankingTests.swift
//  MindArenaTests
//
//  Created by Mohamed Naeem on 28/12/2026.
//

import Foundation
import Testing
@testable import MindArena

// Tests for F3 (rooms) and F8 (leaderboards).
@MainActor
struct RankingTests {
    private func player(_ id: String, _ score: Int, correct: Int = 0) -> RoomPlayer {
        RoomPlayer(id: id, nickname: id, level: 1, score: score, correctCount: correct)
    }

    // MARK: Rooms

    @Test func everyPhoneShowsTheSamePlaces() {
        let players = [player("c", 500), player("a", 500), player("b", 500, correct: 4), player("d", 900)]
        let places = MatchStanding.ranked(players, myID: "a")
        #expect(places.map(\.id) == ["d", "b", "a", "c"])
        #expect(places.map(\.place) == [1, 2, 2, 2])
        #expect(places.first(where: \.isCurrentUser)?.id == "a")
        #expect(MatchStanding.ranked(players.reversed(), myID: "a") == places)
    }

    private func outcome(_ mine: Int, _ others: Int...) -> MatchOutcome {
        let players = [player("me", mine)] + others.enumerated().map { player("p\($0)", $1) }
        return MatchOutcome(MatchStanding.ranked(players, myID: "me"))
    }

    @Test func samePointsIsADraw() {
        #expect(outcome(500, 500) == .draw)
        #expect(outcome(500, 500, 200) == .draw)
        #expect(outcome(500, 200) == .won)
        #expect(outcome(200, 500) == .lost)
        // Two others share the first place.
        #expect(outcome(200, 500, 500) == .lost)
    }

    @Test func nobodyWinsWithoutPoints() {
        #expect(outcome(0, 0) == .draw)
        #expect(outcome(0) == .lost)
        for place in 1...4 { #expect(XPEngine.multiplayer(correct: 0, placement: place) == 0) }
        #expect(XPEngine.multiplayer(correct: 0, placement: 1, isDraw: true) == 0)
    }

    @Test func friendMatchesGiveNoXP() {
        for place in 1...4 { #expect(XPEngine.multiplayer(correct: 10, placement: place, isFriendly: true) == 0) }
        #expect(XPEngine.multiplayer(correct: 10, placement: 1, isDraw: true, isFriendly: true) == 0)
    }

    @Test func drawGivesXPBetweenFirstAndSecond() {
        let draw = XPEngine.multiplayer(correct: 4, placement: 1, isDraw: true)
        #expect(draw < XPEngine.multiplayer(correct: 4, placement: 1))
        #expect(draw > XPEngine.multiplayer(correct: 4, placement: 2))
    }

    @Test func searchFindsCodesAndNames() async throws {
        let model = RoomBrowserViewModel(service: MockRoomService())
        await model.load()
        let room = try #require(model.rooms.first)
        model.searchText = room.code.lowercased()
        #expect(model.visibleRooms.contains(room))
        #expect(model.typedCode == room.code)
        model.searchText = "abc"
        #expect(model.typedCode == nil)
        model.searchText = ""
        model.filter = .category(room.category)
        #expect(model.visibleRooms.allSatisfy { $0.category == room.category })
    }

    // After a game the old code isn't in the box any more, and every room is shown again.
    @Test func leavingEmptiesTheSearch() async {
        let model = RoomBrowserViewModel(service: MockRoomService())
        await model.load()
        model.searchText = "ZZZZZZ"
        await model.join()
        #expect(model.joinError != nil)
        model.clearSearch()
        #expect(model.searchText.isEmpty && model.typedCode == nil && model.joinError == nil)
        #expect(model.visibleRooms.count == model.rooms.count)
    }

    @Test func roomCodesAreEasyToRead() {
        for _ in 0..<200 {
            let code = GameRoom.makeCode()
            #expect(code.count == 6)
            #expect(!code.contains { "O0I1".contains($0) })
        }
    }

    // MARK: Leaderboard

    private let board = LeaderboardEntry.ranked([("1", "Sam", 200), ("2", "Alex", 300), ("3", "Jo", 200), ("4", "Lee", 90)], myID: "1")

    @Test func sameXPSharesTheRank() {
        #expect(board.map(\.name) == ["Alex", "Jo", "Sam", "Lee"])
        #expect(board.map(\.rank) == [1, 2, 2, 4])
    }

    @Test func xpToMoveUpPassesTheNextScore() throws {
        let mine = board.first { $0.isCurrentUser }
        let me = try #require(mine)
        #expect(LeaderboardEntry.xpToNext(for: me, in: board) == 101)
        #expect(LeaderboardEntry.xpToNext(for: board[0], in: board) == 0)
        #expect(LeaderboardEntry.xpToNext(for: board[3], in: board) == 111)
    }

    @Test func categoriesAreNeverWeekly() {
        let model = LeaderboardViewModel(service: MockQuizService.shared)
        #expect(model.isWeekly)
        model.category = .memory
        #expect(!model.isWeekly)
        model.category = nil
        model.scope = .allTime
        #expect(!model.isWeekly)
    }
}
