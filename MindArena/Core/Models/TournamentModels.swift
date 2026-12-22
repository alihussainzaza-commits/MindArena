//
//  TournamentModels.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import Foundation

enum TournamentStatus: String, Codable {
    case scheduled, registrationOpen, live, completed, cancelled

    var title: String {
        switch self {
        case .scheduled: "Scheduled"
        case .registrationOpen: "Registration open"
        case .live: "Live"
        case .completed: "Completed"
        case .cancelled: "Cancelled"
        }
    }
}

// A knockout tournament made of rounds of 10 questions.
struct Tournament: Identifiable, Hashable {
    let id: String
    var name: String
    var hostName: String
    var quizTitle: String
    var category: CategoryToken
    var maxPlayers: Int
    var registeredCount: Int
    var timerSeconds: Int = 20
    var questionsPerRound: Int = 10
    var startAt: Date
    var visibility: RoomVisibility = .public
    var status: TournamentStatus = .registrationOpen
    var shuffleAnswers: Bool = false
    var allowSpectators: Bool = false
    var rewardXP: Int = 500
    var rewardBadge: String = "Campus Champion"
    // Whether the signed-in player has a place.
    var isRegistered: Bool = false
    var isCheckedIn: Bool = false
    var hostId: String = ""
    var quizId: String = ""

    var rounds: Int { BracketBuilder.rounds(for: maxPlayers) }

    // Check-in opens an hour before the start, or as soon as the host starts.
    var isCheckInOpen: Bool {
        switch status {
        case .live: true
        case .scheduled, .registrationOpen: startAt.timeIntervalSinceNow < 3600
        case .completed, .cancelled: false
        }
    }

    // A place can only be given up before checking in and before round 1.
    var canWithdraw: Bool {
        isRegistered && !isCheckedIn && (status == .scheduled || status == .registrationOpen)
    }

    var categoryName: String {
        SeedData.categories.first { $0.token == category }?.name ?? category.rawValue.capitalized
    }

    // Shown in the user's own time zone.
    var scheduleText: String {
        startAt.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute())
    }

    var registrationText: String { "\(registeredCount) of \(maxPlayers) registered" }

    // Copies the edited form back onto the event.
    mutating func apply(_ settings: TournamentSettings) {
        name = settings.name.trimmingCharacters(in: .whitespaces)
        if let quiz = settings.quiz {
            quizTitle = quiz.title
            category = quiz.category
            questionsPerRound = quiz.questionCount
        }
        maxPlayers = settings.playerLimit
        timerSeconds = settings.timerSeconds
        startAt = settings.startAt
        visibility = settings.visibility
        shuffleAnswers = settings.shuffleAnswers
        allowSpectators = settings.allowSpectators
    }
}

// One round on the player's "path to the final".
struct TournamentRoundStep: Identifiable, Hashable {
    enum Stage: Hashable { case complete, upNext, locked }

    let id: Int
    var name: String
    var stage: Stage
    var detail: String
}

// A match in the bracket. A nil player means the slot isn't decided yet.
struct BracketMatch: Identifiable, Hashable {
    let id: String
    var round: Int
    var playerA: String?
    var playerB: String?
    var winner: String?
    var isBye: Bool = false
    // Player uids, so a player can find their own match.
    var playerAId: String?
    var playerBId: String?
    // The room the two players meet in, once the host opens it.
    var roomId: String?
    var roomCode: String?

    // Position in its round, from 1. Ids look like "r2-3".
    var slot: Int { Int(id.split(separator: "-").last ?? "") ?? 1 }
    var isDecided: Bool { winner != nil }
    var winnerId: String? {
        if winner == nil { return nil }
        if winner == playerA { return playerAId }
        return winner == playerB ? playerBId : nil
    }
    var isReady: Bool { playerA != nil && playerB != nil && !isBye }

    func involves(_ name: String) -> Bool { playerA == name || playerB == name }
}

// A player's place in a tournament, as the host sees it.
struct TournamentRegistration: Identifiable, Hashable {
    let id: String
    var name: String
    var checkedIn: Bool
}

// A creator offering one of their published quizzes to an event.
struct QuizSubmission: Identifiable, Hashable {
    enum Status: Hashable { case pending, accepted, declined }

    let id: String
    var quizTitle: String
    var creatorName: String
    var questionCount: Int
    var status: Status = .pending
    var feedback: String = ""
}

// What the host fills in on the tournament setup form.
struct TournamentSettings: Hashable {
    var name = ""
    var quiz: QuizSummary?
    var playerLimit = 32
    var visibility: RoomVisibility = .public
    var timerSeconds = 20
    var startAt = Date.now.addingTimeInterval(7 * 24 * 3600)
    var shuffleAnswers = false
    var allowSpectators = false

    static let playerLimits = [4, 8, 16, 32, 64]

    var isNameValid: Bool {
        (2...30).contains(name.trimmingCharacters(in: .whitespaces).count)
    }

    var isValid: Bool { isNameValid && quiz != nil && startAt > .now }

    init() {}

    // Fills the form from an existing tournament when the host edits it.
    init(from tournament: Tournament, quiz: QuizSummary?) {
        name = tournament.name
        self.quiz = quiz
        playerLimit = tournament.maxPlayers
        visibility = tournament.visibility
        timerSeconds = tournament.timerSeconds
        startAt = tournament.startAt
        shuffleAnswers = tournament.shuffleAnswers
        allowSpectators = tournament.allowSpectators
    }
}

enum CancelReason: String, CaseIterable, Identifiable {
    case scheduling = "Scheduling conflict"
    case lowRegistration = "Fewer than 2 players registered"
    case technical = "Technical problem"
    case other = "Other"

    var id: String { rawValue }
}
