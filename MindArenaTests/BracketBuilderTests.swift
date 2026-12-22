//
//  BracketBuilderTests.swift
//  MindArenaTests
//
//  Created by Ali Hussain on 22/12/2026.
//

import Testing
@testable import MindArena

struct BracketBuilderTests {
    private func players(_ count: Int) -> [BracketBuilder.Entrant] {
        (1...count).map { .init(id: "id\($0)", name: "P\($0)") }
    }

    // Decides one match and moves the winner on.
    private func decide(_ id: String, winner: MatchSide, in matches: [BracketMatch]) -> [BracketMatch] {
        var matches = matches
        if let index = matches.firstIndex(where: { $0.id == id }) { matches[index].decide(winner) }
        return BracketBuilder.advance(matches)
    }

    @Test func roundsAndByes() {
        #expect(BracketBuilder.rounds(for: 2) == 1)
        #expect(BracketBuilder.rounds(for: 3) == 2)
        #expect(BracketBuilder.rounds(for: 32) == 5)
        #expect(BracketBuilder.byes(for: 3) == 1)
        #expect(BracketBuilder.byes(for: 8) == 0)
    }

    @Test func onePlayerCannotStart() {
        #expect(BracketBuilder.firstRound(players(1)).isEmpty)
    }

    @Test func threePlayersGiveTheFirstPlayerABye() throws {
        let matches = BracketBuilder.firstRound(players(3))
        let final = try #require(matches.first { $0.round == 2 })
        #expect(final.playerA == "P1")
        #expect(final.playerAId == "id1")
        #expect(final.playerB == nil)
        #expect(BracketBuilder.playable(matches).map(\.id) == ["r1-2"])
    }

    @Test(arguments: 2...17)
    func everyBracketEndsWithOneChampion(count: Int) {
        var matches = BracketBuilder.firstRound(players(count))
        var played = 0
        while let next = BracketBuilder.playable(matches).first {
            matches = decide(next.id, winner: .b, in: matches)
            played += 1
        }
        // In a knockout every match puts out one player.
        #expect(played == count - 1)
        #expect(BracketBuilder.champion(matches) != nil)
    }

    @Test func tieGoesToTheFasterPlayer() {
        #expect(BracketBuilder.winner(scoreA: 100, scoreB: 100, timeA: 9, timeB: 5) == .b)
        #expect(BracketBuilder.winner(scoreA: 200, scoreB: 100, timeA: 9, timeB: 5) == .a)
    }

    @Test func neverAnsweringDoesNotWinATie() {
        let silent = BracketBuilder.totalTime(answers: [], questions: 5, timer: 20)
        let tried = BracketBuilder.totalTime(answers: [12, 15], questions: 5, timer: 20)
        #expect(silent == 100)
        #expect(tried == 87)
        #expect(BracketBuilder.winner(scoreA: 0, scoreB: 0, timeA: silent, timeB: tried) == .b)
    }

    @Test func rightPlayerAdvancesWhenNamesAreTheSame() throws {
        var matches = BracketBuilder.firstRound([.init(id: "id1", name: "Sam"), .init(id: "id2", name: "Sam"),
                                                 .init(id: "id3", name: "Sam"), .init(id: "id4", name: "Sam")])
        // The first match is id1 against id4.
        matches = decide("r1-1", winner: .b, in: matches)
        let final = try #require(matches.first { $0.round == 2 })
        #expect(final.playerAId == "id4")
    }

    @Test func oldMatchesWithOnlyANameStillWork() {
        let match = BracketMatch(id: "r1-1", round: 1, playerA: "P1", playerB: "P2", winner: "P2",
                                 playerAId: "id1", playerBId: "id2")
        #expect(match.winnerId == "id2")
    }

    @Test func startedTournamentCannotBeEdited() {
        var event = SeedData.tournaments[0]
        #expect(event.canEdit)
        event.status = .live
        #expect(!event.canEdit)
    }

    @Test func missingPlayerLoses() {
        #expect(BracketBuilder.walkover(aIsHere: true, bIsHere: true) == nil)
        #expect(BracketBuilder.walkover(aIsHere: true, bIsHere: false) == .a)
        #expect(BracketBuilder.walkover(aIsHere: false, bIsHere: true) == .b)
        #expect(BracketBuilder.walkover(aIsHere: false, bIsHere: false) == .nobody)
    }

    @Test func doubleNoShowGivesTheNextPlayerABye() throws {
        var matches = BracketBuilder.firstRound(players(4))
        matches = decide("r1-1", winner: .nobody, in: matches)
        #expect(!BracketBuilder.isOver(matches))
        matches = decide("r1-2", winner: .a, in: matches)
        let final = try #require(matches.first { $0.round == 2 })
        #expect(final.isBye)
        #expect(final.winnerId == "id2")
        #expect(BracketBuilder.champion(matches) == "P2")
    }

    @Test func nobodyTurnsUp() {
        var matches = BracketBuilder.firstRound(players(4))
        matches = decide("r1-1", winner: .nobody, in: matches)
        matches = decide("r1-2", winner: .nobody, in: matches)
        #expect(BracketBuilder.isOver(matches))
        #expect(BracketBuilder.champion(matches) == nil)
    }
}
