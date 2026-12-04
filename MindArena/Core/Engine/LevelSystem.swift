//
//  LevelSystem.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import Foundation

// Works out a player's level and title from their total XP, and how far they
// are through the current level.
enum LevelSystem {
    // Total XP needed to reach each level. First value is Level 1.
    static let thresholds: [Int] = [0, 100, 300, 600, 1000, 1500, 2100, 3000,
                                    4000, 5200, 6600, 8200]

    // The level a given total XP falls into.
    static func level(for totalXP: Int) -> Int {
        var level = 1
        for (index, threshold) in thresholds.enumerated() where totalXP >= threshold {
            level = index + 1
        }
        return level
    }

    // The title shown for a level, e.g. "Curious Challenger".
    static func title(forLevel level: Int) -> String {
        switch level {
        case ...2: "Newcomer"
        case 3...4: "Quick Learner"
        case 5...6: "Sharp Thinker"
        case 7...8: "Curious Challenger"
        case 9...10: "Arena Strategist"
        default: "MindArena Master"
        }
    }

    // How much more XP is needed to reach the next level (0 at the top).
    static func xpToNextLevel(fromTotalXP totalXP: Int) -> Int {
        let level = level(for: totalXP)
        guard level < thresholds.count else { return 0 }
        return thresholds[level] - totalXP
    }

    // Progress through the current level, from 0 to 1.
    static func progressInLevel(fromTotalXP totalXP: Int) -> Double {
        let level = level(for: totalXP)
        guard level < thresholds.count else { return 1 }
        let floor = thresholds[level - 1]
        let ceiling = thresholds[level]
        let span = ceiling - floor
        guard span > 0 else { return 1 }
        return Double(totalXP - floor) / Double(span)
    }

    // One line summary, e.g. "Level 7 · Curious Challenger · 2,460 XP · 540 XP to Level 8".
    static func summaryLine(forTotalXP totalXP: Int) -> String {
        let level = level(for: totalXP)
        let title = title(forLevel: level)
        let xp = totalXP.formatted()
        let toNext = xpToNextLevel(fromTotalXP: totalXP)
        if toNext > 0 {
            return "Level \(level) · \(title) · \(xp) XP · \(toNext.formatted()) XP to Level \(level + 1)"
        }
        return "Level \(level) · \(title) · \(xp) XP"
    }
}
