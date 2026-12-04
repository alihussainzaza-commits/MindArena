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
}
