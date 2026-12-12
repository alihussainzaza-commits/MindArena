//
//  AdaptiveDifficulty.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import Foundation

// Decides Atlas's level during a match. Three correct answers in a row raise
// it one step and two missed answers in a row lower it. Kept separate from
// the views so it can be unit tested.
struct AdaptiveDifficulty: Equatable {
    private(set) var level: Difficulty
    private(set) var correctStreak = 0
    private(set) var missStreak = 0

    static let streakToRaise = 3
    static let missesToLower = 2

    init(start: Difficulty) {
        level = start
    }

    // Returns true if the level changed.
    @discardableResult
    mutating func record(isCorrect: Bool) -> Bool {
        let before = level
        if isCorrect {
            correctStreak += 1
            missStreak = 0
            if correctStreak >= Self.streakToRaise {
                level = Self.step(level, up: true)
                correctStreak = 0
            }
        } else {
            missStreak += 1
            correctStreak = 0
            if missStreak >= Self.missesToLower {
                level = Self.step(level, up: false)
                missStreak = 0
            }
        }
        return level != before
    }

    // The explanation shown on the adaptive card.
    var message: String {
        if correctStreak > 0 {
            if level == .hard {
                return "\(correctStreak) correct in a row on Hard, the top level. Atlas adjusts accuracy and response time."
            }
            let left = Self.streakToRaise - correctStreak
            return "\(correctStreak) correct in a row. \(left) more raises you above \(level.title). Atlas adjusts accuracy and response time."
        }
        if missStreak > 0 {
            if level == .easy {
                return "One missed answer. You're on Easy, the lowest level. Atlas adjusts accuracy and response time."
            }
            return "One missed answer. Another lowers the difficulty. Atlas adjusts accuracy and response time."
        }
        // The top and bottom levels can only move one way.
        switch level {
        case .hard: return "You're on Hard, the top level. Two misses in a row lower it."
        case .easy: return "You're on Easy. Three correct answers in a row raise it."
        case .medium: return "You're on Medium. Three correct answers raise it and two misses lower it."
        }
    }

    private static func step(_ level: Difficulty, up: Bool) -> Difficulty {
        switch (level, up) {
        case (.easy, true): .medium
        case (.medium, true): .hard
        case (.hard, false): .medium
        case (.medium, false): .easy
        default: level
        }
    }
}

// How Atlas behaves at each level: how often it is right and how long it takes.
enum BotProfile {
    static func accuracy(for level: Difficulty) -> Double {
        switch level {
        case .easy: 0.55
        case .medium: 0.70
        case .hard: 0.85
        }
    }

    // Seconds Atlas takes to answer.
    static func responseRange(for level: Difficulty) -> ClosedRange<Double> {
        switch level {
        case .easy: 9...14
        case .medium: 6...10
        case .hard: 3...7
        }
    }
}
