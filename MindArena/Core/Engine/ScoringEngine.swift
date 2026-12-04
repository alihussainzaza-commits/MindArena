//
//  ScoringEngine.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import Foundation

// Points for one answer. Kept separate from the views so it can be unit tested.
enum ScoringEngine {
    // Answers faster than this get the speed bonus.
    static let quickAnswerSeconds: Double = 10
    static let speedBonus = 50

    // Easy 200 / Medium 400 / Hard 600, plus 50 if answered correctly within 10 seconds.
    // Wrong or unanswered questions are worth 0.
    static func points(difficulty: Difficulty, isCorrect: Bool, secondsTaken: Double) -> Int {
        guard isCorrect else { return 0 }
        let bonus = secondsTaken < quickAnswerSeconds ? speedBonus : 0
        return difficulty.basePoints + bonus
    }
}
