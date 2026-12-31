//
//  Models.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// MARK: - Roles

// The different kinds of user. Guest is someone who joined a room with a code.
enum UserRole: String, Codable, CaseIterable, Identifiable {
    case player
    case quizCreator
    case challengeHost
    case admin
    case guest

    var id: String { rawValue }

    // Name shown in the UI.
    var displayName: String {
        switch self {
        case .player: "Player"
        case .quizCreator: "Quiz Creator"
        case .challengeHost: "Challenge Host"
        case .admin: "Admin"
        case .guest: "Guest"
        }
    }

    // What the role is for, shown where players apply for it.
    var summary: String {
        switch self {
        case .player: "Play quizzes, join rooms and compete."
        case .quizCreator: "Write the quizzes that everyone in MindArena plays."
        case .challengeHost: "Organise live games and tournaments for other players."
        case .admin: "Review questions, reports and role requests."
        case .guest: "Join a single room with a code."
        }
    }

    // What someone with a role you can apply for is expected to do.
    var responsibilities: [String] {
        switch self {
        case .quizCreator: [
            "Write clear questions with correct answers and explanations",
            "Send each quiz to an admin for review before it's published",
            "Fix questions that are sent back with feedback"
        ]
        case .challengeHost: [
            "Create game rooms and run the match",
            "Plan tournaments and manage who takes part",
            "Keep games fair and remove disruptive players"
        ]
        case .player, .admin, .guest: []
        }
    }

    var icon: String {
        switch self {
        case .player: "person"
        case .quizCreator: "pencil"
        case .challengeHost: "person.2"
        case .admin: "checkmark.shield"
        case .guest: "number"
        }
    }

    // Roles a player can apply for in the profile. Admin isn't here on purpose.
    static var openToApply: [UserRole] { allCases.filter(\.requiresApproval) }

    // Creator and host have to be approved by an admin first.
    var requiresApproval: Bool { self == .quizCreator || self == .challengeHost }
}

// MARK: - Categories

// Each category has its own colour.
enum CategoryToken: String, Codable, CaseIterable {
    case reasoning, memory, creativity, language, general

    var color: Color {
        switch self {
        case .reasoning: Color.ma.reasoning
        case .memory: Color.ma.memory
        case .creativity: Color.ma.creativity
        case .language: Color.ma.language
        case .general: Color.ma.general
        }
    }
}

extension CategoryToken {
    // What you do there, in a few words. The longer text in Firestore isn't shown.
    var shortLine: String {
        switch self {
        case .reasoning: "Solve logic puzzles"
        case .memory: "Find matching pairs"
        case .creativity: "Write quick ideas"
        case .language: "Put words in order"
        case .general: "Science, history and more"
        }
    }
}

// A challenge category the player can browse.
struct Category: Identifiable, Hashable {
    let id: String
    let name: String
    let detail: String
    let token: CategoryToken
    let icon: String
    var isActive: Bool = true

    var color: Color { token.color }
}

// MARK: - Difficulty

// Difficulty level, with the base points a correct answer is worth.
enum Difficulty: String, Codable, CaseIterable, Identifiable {
    case easy, medium, hard

    var id: String { rawValue }

    var title: String {
        switch self {
        case .easy: "Easy"
        case .medium: "Medium"
        case .hard: "Hard"
        }
    }

    var blurb: String {
        switch self {
        case .easy: "Build confidence"
        case .medium: "A balanced challenge"
        case .hard: "Push your limits"
        }
    }

    var basePoints: Int {
        switch self {
        case .easy: 200
        case .medium: 400
        case .hard: 600
        }
    }
}

// MARK: - Quiz

// Short info about a quiz, used in the category list.
struct QuizSummary: Identifiable, Hashable {
    let id: String
    let title: String
    let category: CategoryToken
    let difficulty: Difficulty
    let questionCount: Int
    let timePerQuestion: Int
    let creatorName: String
    let plays: Int
}

// MARK: - User

// The signed-in user and their progress.
struct AppUser: Identifiable, Hashable {
    var id: String
    var displayName: String
    var email: String
    var role: UserRole
    var isGuest: Bool = false
    var pendingRoleRequest: UserRole?

    // Progress
    var level: Int = 1
    var totalXP: Int = 0
    var weeklyXP: Int = 0
    var weeklyRank: Int = 0
    var categoryXP: [String: Int] = [:]

    // Settings saved on the device and copied here.
    var prefs: UserPrefs = .init()

    // Admins don't play, so nothing is locked for them.
    func has(_ reward: LevelReward) -> Bool {
        role == .admin || reward.isUnlocked(atLevel: level)
    }

    var avatarTint: Color {
        has(.sharpThinker) ? (prefs.avatarColor?.color ?? Color.ma.primary) : Color.ma.primary
    }
}

// The user's accessibility and practice settings.
struct UserPrefs: Hashable {
    var ageRange: AgeRange = .a18to24
    var reducedMotion: Bool = false
    var soundOn: Bool = true
    var textSize: TextSizePref = .medium
    // nil is the normal orange. Unlocked at level 5.
    var avatarColor: CategoryToken?
}

// Age range only changes the recommended practice difficulty. It's first set from the date of birth.
enum AgeRange: String, CaseIterable, Identifiable {
    case a9to13 = "9–13"
    case a14to17 = "14–17"
    case a18to24 = "18–24"
    case a25to36 = "25–36"
    case a37to63 = "37–63"
    case a64plus = "64+"

    var id: String { rawValue }

    init(age: Int) {
        self = switch age {
        case ..<14: .a9to13
        case ..<18: .a14to17
        case ..<25: .a18to24
        case ..<37: .a25to36
        case ..<64: .a37to63
        default: .a64plus
        }
    }
}

enum TextSizePref: String, CaseIterable, Identifiable {
    case small = "Small"
    case medium = "Medium"
    case large = "Large"

    var id: String { rawValue }
}
