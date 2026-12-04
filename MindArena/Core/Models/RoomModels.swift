//
//  RoomModels.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import Foundation

// MARK: - Room

// Where a room is in its life: waiting in the lobby, playing, paused by the host, or finished.
enum RoomStatus: String, Codable {
    case lobby, live, paused, ended

    var title: String {
        switch self {
        case .lobby: "Waiting"
        case .live: "In progress"
        case .paused: "Paused"
        case .ended: "Ended"
        }
    }
}

enum RoomVisibility: String, Codable, CaseIterable, Identifiable {
    case `public`, `private`

    var id: String { rawValue }

    var title: String {
        switch self {
        case .public: "Public"
        case .private: "Private"
        }
    }
}

// A player's connection state inside a room.
enum PlayerConnection: String, Codable {
    case connected, disconnected, left, removed
}

// Someone sitting in a room.
struct RoomPlayer: Identifiable, Hashable {
    let id: String
    var nickname: String
    var level: Int
    var isReady: Bool = false
    var score: Int = 0
    var correctCount: Int = 0
    var connection: PlayerConnection = .connected
}

// A multiplayer quiz room. The 6-character code is how players join.
struct GameRoom: Identifiable, Hashable {
    let id: String
    var code: String
    var name: String
    var hostName: String
    var quizTitle: String
    var category: CategoryToken
    var questionCount: Int
    // 0 means the room has no timer (e.g. memory rounds).
    var timerSeconds: Int
    var maxPlayers: Int
    var visibility: RoomVisibility = .public
    var status: RoomStatus = .lobby
    var shuffleAnswers: Bool = false
    var allowSpectators: Bool = false
    var players: [RoomPlayer] = []

    var isFull: Bool { players.count >= maxPlayers }

    // The category's display name, e.g. "Reasoning".
    var categoryName: String {
        SeedData.categories.first { $0.token == category }?.name ?? category.rawValue.capitalized
    }

    var timerText: String {
        timerSeconds > 0 ? "\(timerSeconds) sec / question" : "No timer"
    }
}

// MARK: - Joining

// Why a room code didn't work. Each one has its own advice for the player.
enum RoomJoinError: LocalizedError, Equatable {
    case notFound
    case full
    case alreadyStarted
    case closed

    var errorDescription: String? {
        switch self {
        case .notFound: "That room could not be found"
        case .full: "That room is full"
        case .alreadyStarted: "That game has already started"
        case .closed: "That room is closed"
        }
    }

    var advice: String {
        switch self {
        case .notFound: "Check the 6-character code with your host."
        case .full: "Wait for a free spot, then try again."
        case .alreadyStarted: "You can only reconnect if you were already in the room."
        case .closed: "Ask the host for a new code."
        }
    }
}

// MARK: - Results

// One line in the final standings.
struct MatchStanding: Identifiable, Hashable {
    let id: String
    var place: Int
    var name: String
    var points: Int
    var isCurrentUser: Bool = false
}

// What a player sees after a match.
struct MatchResult: Hashable {
    var quizTitle: String
    var points: Int
    var correct: Int
    var total: Int
    var xpEarned: Int
    var badgeTitle: String?
    var badgeDetail: String?
    var standings: [MatchStanding]
    var strengthTip: String
}

// One question in the answer review.
struct AnswerReviewItem: Identifiable, Hashable {
    let id: String
    var number: Int
    var question: String
    var options: [String]
    var correctIndex: Int
    // nil when the player ran out of time.
    var chosenIndex: Int?
    var explanation: String

    var isCorrect: Bool { chosenIndex == correctIndex }
}
