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

    var explanation: String {
        switch self {
        case .public: "Everyone can see this room and join."
        case .private: "Only friends with the code can join."
        }
    }

    var icon: String { self == .public ? "globe" : "lock" }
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
    // Used during a live question so the host can see who has answered.
    var hasAnswered: Bool = false
    // 0-based number of the last question they answered, -1 before any.
    var answeredIndex: Int = -1
}

// One submitted answer, saved to rooms/{roomId}/answers/{uid_questionIndex}.
struct RoomAnswer: Hashable {
    let playerID: String
    let questionIndex: Int
    let choice: Int
    let isCorrect: Bool
    let points: Int
    let secondsTaken: Double
}

// Who starts the match.
enum StartMode: String, Codable, CaseIterable, Identifiable {
    case hostStarts, autoWhenReady

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hostStarts: "Host starts"
        case .autoWhenReady: "Auto-start when all ready"
        }
    }
}

// What the host fills in on the "Create a game room" screen.
struct RoomSettings: Hashable {
    var name = ""
    var quiz: QuizSummary?
    var playerLimit = 4
    var visibility: RoomVisibility = .public
    var timerSeconds = 20
    var startMode: StartMode = .hostStarts
    var shuffleAnswers = false
    var allowSpectators = false
    var hostPlays = true
    // A room made by a player instead of a host. These never give XP.
    var isFriendly = false

    static let playerLimits = [2, 4, 6, 8, 10, 16]
    static let timerOptions = [10, 15, 20, 30, 45, 60]

    // Room names follow the same 2–30 character rule as display names.
    var isNameValid: Bool {
        (2...30).contains(name.trimmingCharacters(in: .whitespaces).count)
    }

    var isValid: Bool { isNameValid && quiz != nil }
}

// Reasons the host can pick when removing a player.
enum RemovalReason: String, CaseIterable, Identifiable {
    case disruptive = "Disruptive behaviour"
    case nickname = "Inappropriate nickname"
    case requested = "Player asked to leave"
    case other = "Other"

    var id: String { rawValue }
}

// Everything on the host's dashboard.
struct HostDashboard: Hashable {
    var liveGames: Int
    var scheduledEvents: Int
    var playersToday: Int
    var liveRoom: GameRoom?
    var liveQuestion: Int
    var upcoming: [Tournament]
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
    // 1-based number of the question being played.
    var currentQuestion: Int = 1
    var hostId: String = ""
    var startMode: StartMode = .hostStarts
    // Players the host removed. They can't join this room again.
    var removedIDs: Set<String> = []
    // Kept so their points still show in the final standings.
    var removedPlayers: [RoomPlayer] = []
    var quizId: String = ""
    // Set by the host each time a question is shown, so everyone's timer matches.
    var questionStartedAt: Date?
    // When the host paused. The timer is frozen until they resume.
    var pausedAt: Date?
    // Set when the room is a tournament match, so it's saved as a tournament game.
    var tournamentId: String = ""
    // The host answers the questions too, instead of only running the game.
    var hostPlays: Bool = false
    // Made by a player, public or private. No XP or badges, or friends could give each other wins.
    var isFriendly: Bool = false

    static let friendlyNote = "Friend matches give no XP or badges."

    var isFull: Bool { players.count >= maxPlayers }
    var hasTimer: Bool { timerSeconds > 0 }

    // 0-based index of the question being played.
    var questionIndex: Int { currentQuestion - 1 }

    // Seconds left on the current question, worked out from when it started.
    // While paused it stays at the value it had when the host paused.
    // Uses the server's clock so every phone shows the same countdown.
    func timeLeft(at now: Date = ServerClock.now) -> Int {
        guard timerSeconds > 0, let started = questionStartedAt else { return timerSeconds }
        let end = status == .paused ? (pausedAt ?? now) : now
        let elapsed = end.timeIntervalSince(started)
        return max(0, timerSeconds - Int(elapsed.rounded(.down)))
    }

    // The category's display name, e.g. "Reasoning".
    var categoryName: String {
        SeedData.categories.first { $0.token == category }?.name ?? category.rawValue.capitalized
    }

    var timerText: String {
        timerSeconds > 0 ? "\(timerSeconds) sec / question" : "No timer"
    }

    // Makes a random 6-character code. Letters like O/0 and I/1 are left out so
    // codes are easy to read out loud.
    static func makeCode() -> String {
        let characters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return String((0..<6).map { _ in characters.randomElement() ?? "A" })
    }
}

// MARK: - Joining

// Why a room code didn't work. Each one has its own advice for the player.
enum RoomJoinError: LocalizedError, Equatable {
    case notFound
    case full
    case alreadyStarted
    case closed
    case removed

    var errorDescription: String? {
        switch self {
        case .notFound: "That room could not be found"
        case .full: "That room is full"
        case .alreadyStarted: "That game has already started"
        case .closed: "That room is closed"
        case .removed: "You were removed from this room"
        }
    }

    var advice: String {
        switch self {
        case .notFound: "Check the 6-character code with your host."
        case .full: "Wait for a free spot, then try again."
        case .alreadyStarted: "You can only reconnect if you were already in the room."
        case .closed: "Ask the host for a new code."
        case .removed: "Removed players can't rejoin. Try another room."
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

    // Highest score first. Players with the same score share the place (1, 1, 3).
    // The order inside a shared place is the same on every phone.
    static func ranked(_ players: [RoomPlayer], myID: String?) -> [MatchStanding] {
        let sorted = players.sorted { ($0.score, $0.correctCount, $1.id) > ($1.score, $1.correctCount, $0.id) }
        return sorted.map { player in
            MatchStanding(id: player.id, place: (sorted.firstIndex { $0.score == player.score } ?? 0) + 1,
                          name: player.nickname, points: player.score, isCurrentUser: player.id == myID)
        }
    }
}

// How a match ended for the player.
enum MatchOutcome: Hashable {
    case won, draw, lost

    // A shared first place is a draw. Nobody wins a game without points.
    init(_ standings: [MatchStanding]) {
        let first = standings.filter { $0.place == 1 }
        if !first.contains(where: \.isCurrentUser) {
            self = .lost
        } else if first.count > 1 {
            self = .draw
        } else {
            self = first[0].points > 0 ? .won : .lost
        }
    }
}

// What a player sees after a match.
struct MatchResult: Hashable {
    var quizTitle: String
    var points: Int
    var correct: Int
    var total: Int
    var xpEarned: Int
    var newBadge: BadgeUnlock?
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
