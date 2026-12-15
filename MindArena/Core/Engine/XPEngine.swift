//
//  XPEngine.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 15/12/2026.
//

import Foundation

// All the XP rules in one place, so every mode gives XP the same way.
// The levels screen reads these numbers too.
enum XPEngine {
    // Multiplayer
    static let perCorrectMultiplayer = 15
    static let placementBonuses = [80, 60, 40]
    static let otherPlacementBonus = 20

    // Bot practice
    static let perCorrectPractice = 5
    static let practiceBase = 20

    // Mini-games
    static let miniGameComplete = 40
    static let miniGamePerfect = 60

    // Tournaments
    static let championBonus = 500

    // 15 per correct answer plus a bonus for the place (1st 80, 2nd 60, 3rd 40, 4th+ 20).
    static func multiplayer(correct: Int, placement: Int) -> Int {
        max(0, correct) * perCorrectMultiplayer + placementBonus(for: placement)
    }

    static func placementBonus(for placement: Int) -> Int {
        guard placement >= 1 else { return 0 }
        return placement <= placementBonuses.count ? placementBonuses[placement - 1] : otherPlacementBonus
    }

    // 5 per correct answer plus 20 for finishing.
    static func practice(correct: Int) -> Int {
        max(0, correct) * perCorrectPractice + practiceBase
    }

    // 40 for finishing a mini-game, 60 if it was perfect.
    static func miniGame(perfect: Bool) -> Int {
        perfect ? miniGamePerfect : miniGameComplete
    }
}
