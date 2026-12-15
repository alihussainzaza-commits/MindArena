//
//  BotModels.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import Foundation

// The starting level the player picks for a bot match.
enum BotStart: String, CaseIterable, Identifiable {
    case easy, adaptive, hard

    var id: String { rawValue }

    var title: String { rawValue.capitalized }

    // The difficulty the match begins on. Adaptive starts in the middle.
    var startingDifficulty: Difficulty {
        switch self {
        case .easy: .easy
        case .adaptive: .medium
        case .hard: .hard
        }
    }
}

// Atlas changes expression during the match.
enum BotMood {
    case neutral, thinking, happy, defeated

    var icon: String {
        switch self {
        case .neutral: "face.smiling"
        case .thinking: "ellipsis.bubble"
        case .happy: "hands.clap"
        case .defeated: "face.dashed"
        }
    }

    var label: String {
        switch self {
        case .neutral: "Atlas is ready"
        case .thinking: "Atlas is thinking"
        case .happy: "Atlas scored"
        case .defeated: "Atlas missed"
        }
    }
}

// What the player chose on the setup screen.
struct BotSetup: Hashable {
    var category: CategoryToken = .reasoning
    var start: BotStart = .adaptive
    var questionCount = 10
    var timerSeconds = 20

    var setTitle: String { "Mind Sprint" }
}

// The outcome of a finished bot match.
struct BotMatchResult: Hashable {
    var playerScore: Int
    var atlasScore: Int
    var correct: Int
    var total: Int
    var xpEarned: Int
    var finalDifficulty: Difficulty
    // What Atlas learned about the player this match.
    var insight: String = ""

    var playerWon: Bool { playerScore >= atlasScore }
    var accuracy: Int { total == 0 ? 0 : Int((Double(correct) / Double(total) * 100).rounded()) }
}
