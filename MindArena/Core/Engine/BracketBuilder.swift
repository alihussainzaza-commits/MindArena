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
            var match = BracketMatch(id: "r1-\(index + 1)", round: 1, playerA: a.name,
                                     playerB: b?.name ?? "Bye", isBye: b == nil,
                                     playerAId: a.id, playerBId: b?.id)
            if b == nil { match.decide(.a) }
            matches.append(match)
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
    // Goes round by round because an empty place can decide the next match too.
    static func advance(_ matches: [BracketMatch]) -> [BracketMatch] {
        var result = matches
        for round in Set(matches.map(\.round)).sorted() {
            for match in result where match.round == round && match.isDecided {
                let nextSlot = (match.slot + 1) / 2
                guard let next = result.firstIndex(where: { $0.round == round + 1 && $0.slot == nextSlot }) else { continue }
                if match.slot % 2 == 1 {
                    result[next].playerA = match.winner
                    result[next].playerAId = match.winnerId
                } else {
                    result[next].playerB = match.winner
                    result[next].playerBId = match.winnerId
                }
                fillEmptyPlace(&result[next])
            }
        }
        return result
    }

    // MARK: No-shows

    // Takes the winner's place when neither player turned up.
    static let noShow = "No-show"

    // Who goes through when someone is missing. Nil means both are here, so they play.
    static func walkover(aIsHere: Bool, bIsHere: Bool) -> MatchSide? {
        switch (aIsHere, bIsHere) {
        case (true, true): nil
        case (true, false): .a
        case (false, true): .b
        case (false, false): .nobody
        }
    }

    // A player whose opponent's match had no winner goes through like a bye.
    private static func fillEmptyPlace(_ match: inout BracketMatch) {
        guard !match.isDecided, let a = match.playerA, let b = match.playerB,
              a == noShow || b == noShow else { return }
        match.isBye = true
        match.decide(a == noShow ? .b : .a)
        // Both places are empty, so nobody goes through here either.
        if a == noShow && b == noShow { match.decide(.nobody) }
    }

    // True once the final is decided, even if nobody turned up for it.
    static func isOver(_ matches: [BracketMatch]) -> Bool {
        guard let last = matches.map(\.round).max() else { return false }
        return matches.contains { $0.round == last && $0.isDecided }
    }

    // Higher score wins. A tie goes to whoever answered faster in total.
    static func winner(scoreA: Int, scoreB: Int, timeA: Double, timeB: Double) -> MatchSide {
        if scoreA != scoreB { return scoreA > scoreB ? .a : .b }
        return timeA <= timeB ? .a : .b
    }

    // Seconds used in the whole match. A question with no answer counts as the full
    // time, otherwise someone who never answered would win every tie.
    static func totalTime(answers: [Double], questions: Int, timer: Int) -> Double {
        let missed = max(questions - answers.count, 0)
        return answers.reduce(0, +) + Double(missed * (timer > 0 ? timer : 60))
    }

    // Matches that can be played now: both players known and no winner yet.
    static func playable(_ matches: [BracketMatch]) -> [BracketMatch] {
        matches.filter { $0.isReady && !$0.isDecided }
    }

    // The winner of the final, once it has been played.
    static func champion(_ matches: [BracketMatch]) -> String? {
        guard let last = matches.map(\.round).max() else { return nil }
        let winner = matches.first { $0.round == last }?.winner
        return winner == noShow ? nil : winner
    }
}
