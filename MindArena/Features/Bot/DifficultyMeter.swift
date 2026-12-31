//
//  DifficultyMeter.swift
//  MindArena
//
//  Created by Mohamed Naeem Marhoon on 31/12/2026.
//

import Foundation

// What the Atlas header shows about the level: the bars next to Atlas and the dots
// next to the player. Only reads AdaptiveDifficulty, its rules stay the same.
struct DifficultyMeter: Equatable {
    // 1 = Easy, 2 = Medium, 3 = Hard.
    let bars: Int
    // Right answers in a row, shown as filled dots.
    let filledDots: Int
    // One miss: the first dot shows in the warning colour.
    let isWarning: Bool
    let levelTitle: String
    let accessibilityText: String

    static let dotCount = AdaptiveDifficulty.streakToRaise

    // `justRaised` shows the third dot full for a moment, because the streak resets to 0
    // as soon as the level goes up.
    init(_ adaptive: AdaptiveDifficulty, justRaised: Bool = false) {
        let level = adaptive.level
        bars = Self.rank(of: level)
        levelTitle = level.title
        // At the top a streak can't raise anything, and at the bottom a miss can't lower it,
        // so those aren't shown.
        let streak = justRaised ? Self.dotCount : (level == .hard ? 0 : adaptive.correctStreak)
        filledDots = min(streak, Self.dotCount)
        isWarning = !justRaised && level != .easy && adaptive.missStreak > 0
        accessibilityText = Self.describe(level: level, streak: filledDots, isWarning: isWarning, justRaised: justRaised)
    }

    static func rank(of level: Difficulty) -> Int {
        switch level {
        case .easy: 1
        case .medium: 2
        case .hard: 3
        }
    }

    // e.g. "Medium. 2 right in a row, 1 more makes it harder."
    private static func describe(level: Difficulty, streak: Int, isWarning: Bool, justRaised: Bool) -> String {
        let name = level.title
        if justRaised { return "\(name). It just got harder." }
        if isWarning { return "\(name). 1 miss, another makes it easier." }
        if level == .hard { return "\(name), the top level." }
        let left = dotCount - streak
        let more = "\(left) more \(left == 1 ? "makes" : "make") it harder."
        guard streak > 0 else { return "\(name). \(dotCount) right in a row makes it harder." }
        return "\(name). \(streak) right in a row, \(more)"
    }
}
