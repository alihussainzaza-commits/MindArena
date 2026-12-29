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
    // Halfway between the 1st and the 2nd place.
    static let drawBonus = 70

    // Bot practice
    static let perCorrectPractice = 5
    static let practiceBase = 20

    // Mini-games
    static let miniGameComplete = 40
    static let miniGamePerfect = 60

    // Tournaments
    static let championBonus = 500

    // 15 per correct answer plus a bonus for the place (1st 80, 2nd 60, 3rd 40, 4th+ 20).
    // Without a right answer there's no XP, so an empty game can't be used to collect it.
    // Friend matches never give XP.
    static func multiplayer(correct: Int, placement: Int, isDraw: Bool = false, isFriendly: Bool = false) -> Int {
        guard correct > 0, !isFriendly else { return 0 }
        return correct * perCorrectMultiplayer + (isDraw ? drawBonus : placementBonus(for: placement))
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
