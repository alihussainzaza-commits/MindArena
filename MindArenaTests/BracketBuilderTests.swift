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
    private func decide(_ id: String, winner: String, in matches: [BracketMatch]) -> [BracketMatch] {
        var matches = matches
        if let index = matches.firstIndex(where: { $0.id == id }) { matches[index].winner = winner }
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
            matches = decide(next.id, winner: next.playerB ?? "", in: matches)
            played += 1
        }
        // In a knockout every match puts out one player.
        #expect(played == count - 1)
        #expect(BracketBuilder.champion(matches) != nil)
    }

    @Test func tieGoesToTheFasterPlayer() {
        let match = BracketMatch(id: "r1-1", round: 1, playerA: "P1", playerB: "P2")
        #expect(BracketBuilder.winner(of: match, scoreA: 100, scoreB: 100, timeA: 9, timeB: 5) == "P2")
        #expect(BracketBuilder.winner(of: match, scoreA: 200, scoreB: 100, timeA: 9, timeB: 5) == "P1")
    }

    @Test func missingPlayerLoses() {
        let match = BracketMatch(id: "r1-1", round: 1, playerA: "P1", playerB: "P2")
        #expect(BracketBuilder.walkover(match, aIsHere: true, bIsHere: true) == nil)
        #expect(BracketBuilder.walkover(match, aIsHere: true, bIsHere: false) == "P1")
        #expect(BracketBuilder.walkover(match, aIsHere: false, bIsHere: true) == "P2")
        #expect(BracketBuilder.walkover(match, aIsHere: false, bIsHere: false) == BracketBuilder.noShow)
    }

    @Test func doubleNoShowGivesTheNextPlayerABye() throws {
        var matches = BracketBuilder.firstRound(players(4))
        matches = decide("r1-1", winner: BracketBuilder.noShow, in: matches)
        #expect(!BracketBuilder.isOver(matches))
        matches = decide("r1-2", winner: "P2", in: matches)
        let final = try #require(matches.first { $0.round == 2 })
        #expect(final.isBye)
        #expect(final.winnerId == "id2")
        #expect(BracketBuilder.champion(matches) == "P2")
    }

    @Test func nobodyTurnsUp() {
        var matches = BracketBuilder.firstRound(players(4))
        matches = decide("r1-1", winner: BracketBuilder.noShow, in: matches)
        matches = decide("r1-2", winner: BracketBuilder.noShow, in: matches)
        #expect(BracketBuilder.isOver(matches))
        #expect(BracketBuilder.champion(matches) == nil)
    }
}
