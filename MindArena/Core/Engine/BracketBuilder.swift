//
//  BracketBuilder.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import Foundation

// Knockout bracket maths. Kept separate from the views so it can be unit tested.
enum BracketBuilder {
    // Rounds needed for a single-elimination bracket: 32 players → 5 rounds.
    static func rounds(for players: Int) -> Int {
        guard players > 1 else { return 0 }
        var rounds = 0
        var size = 1
        while size < players {
            size *= 2
            rounds += 1
        }
        return rounds
    }

    // Name of a round counted from 1, e.g. round 1 of 5 is "Round of 32".
    static func roundName(_ round: Int, of totalRounds: Int) -> String {
        switch totalRounds - round {
        case 0: return "Final"
        case 1: return "Semifinal"
        case 2: return "Quarterfinal"
        default:
            let playersLeft = 1 << (totalRounds - round + 1)
            return "Round of \(playersLeft)"
        }
    }

    // Byes needed to fill the bracket up to the next power of two.
    static func byes(for players: Int) -> Int {
        guard players > 1 else { return 0 }
        return (1 << rounds(for: players)) - players
    }

    // MARK: Running the bracket

    struct Entrant: Hashable {
        let id: String
        let name: String
    }

    // Round 1 in sign-up order, plus empty matches for the later rounds.
    // The top half plays the bottom half so byes are spread out, and a bye wins straight away.
    static func firstRound(_ players: [Entrant]) -> [BracketMatch] {
        guard players.count >= 2 else { return [] }
        let totalRounds = rounds(for: players.count)
        let slots = 1 << totalRounds
        var matches: [BracketMatch] = []
        for index in 0..<(slots / 2) {
            let a = players[index]
            let opposite = slots - 1 - index
            let b: Entrant? = opposite < players.count ? players[opposite] : nil
            matches.append(BracketMatch(id: "r1-\(index + 1)", round: 1, playerA: a.name,
                                        playerB: b?.name ?? "Bye", winner: b == nil ? a.name : nil,
                                        isBye: b == nil, playerAId: a.id, playerBId: b?.id))
        }
        if totalRounds > 1 {
            for round in 2...totalRounds {
                for index in 0..<(slots >> round) {
                    matches.append(BracketMatch(id: "r\(round)-\(index + 1)", round: round))
                }
            }
        }
        return advance(matches)
    }

    // Moves every winner into the next round. Matches 1 and 2 feed match 1,
    // 3 and 4 feed match 2, and so on, so neighbouring winners meet.
    static func advance(_ matches: [BracketMatch]) -> [BracketMatch] {
        var result = matches
        for match in matches where match.isDecided {
            let nextSlot = (match.slot + 1) / 2
            guard let next = result.firstIndex(where: { $0.round == match.round + 1 && $0.slot == nextSlot }) else { continue }
            let winnerId = match.winner == match.playerA ? match.playerAId : match.playerBId
            if match.slot % 2 == 1 {
                result[next].playerA = match.winner
                result[next].playerAId = winnerId
            } else {
                result[next].playerB = match.winner
                result[next].playerBId = winnerId
            }
        }
        return result
    }

    // Higher score wins. A tie goes to whoever answered faster in total.
    static func winner(of match: BracketMatch, scoreA: Int, scoreB: Int,
                       timeA: Double, timeB: Double) -> String? {
        if scoreA != scoreB { return scoreA > scoreB ? match.playerA : match.playerB }
        return timeA <= timeB ? match.playerA : match.playerB
    }

    // Matches that can be played now: both players known and no winner yet.
    static func playable(_ matches: [BracketMatch]) -> [BracketMatch] {
        matches.filter { $0.isReady && !$0.isDecided }
    }

    // The winner of the final, once it has been played.
    static func champion(_ matches: [BracketMatch]) -> String? {
        guard let last = matches.map(\.round).max() else { return nil }
        return matches.first { $0.round == last }?.winner
    }
}
