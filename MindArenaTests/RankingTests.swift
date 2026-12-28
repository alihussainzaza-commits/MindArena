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
        #expect(places.map(\.place) == [1, 2, 3, 4])
        #expect(places.first(where: \.isCurrentUser)?.id == "a")
        #expect(MatchStanding.ranked(players.reversed(), myID: "a") == places)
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
