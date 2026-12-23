//
//  LiveGameModels.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import Foundation

// A question shown during a live match.
struct LiveQuestion: Identifiable, Hashable {
    let id: String
    var text: String
    var options: [String]
    var correctIndex: Int
    var explanation: String
    var category: CategoryToken = .reasoning
    var difficulty: Difficulty = .medium
    // An image, audio or video from the creator, shown with the question.
    var media: QuestionMedia?

    static let letters = ["A", "B", "C", "D"]

    var correctLetter: String { Self.letters[correctIndex] }
}

// What the player has done on the current question.
enum AnswerPhase: Equatable {
    case choosing
    // The answer was submitted; points is 0 when it was wrong.
    case locked(choice: Int, points: Int)
    case timedOut
}

// Where the player's connection is during a match.
enum ConnectionPhase: Equatable {
    case online
    case reconnecting(attempt: Int)
    case rejoined
    case expired
}
