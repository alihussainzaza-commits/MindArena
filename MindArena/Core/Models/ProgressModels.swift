//
//  ProgressModels.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import Foundation

// The 12 badges. Badges give no competitive advantage.
enum BadgeID: String, CaseIterable, Identifiable {
    case firstWin, quickThinker, curiousMind, tenWins, perfectRound, onARoll
    case memoryMaster, wordWizard, logicExpert, explorer, comeback, campusChampion

    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstWin: "First Win"
        case .quickThinker: "Quick Thinker"
        case .curiousMind: "Curious Mind"
        case .tenWins: "Ten Wins"
        case .perfectRound: "Perfect Round"
        case .onARoll: "On a Roll"
        case .memoryMaster: "Memory Master"
        case .wordWizard: "Word Wizard"
        case .logicExpert: "Logic Expert"
        case .explorer: "Explorer"
        case .comeback: "Comeback"
        case .campusChampion: "Campus Champion"
        }
    }

    var requirement: String {
        switch self {
        case .firstWin: "Win your first multiplayer match."
        case .quickThinker: "5 correct answers, each under 10 seconds."
        case .curiousMind: "Complete 5 practice matches."
        case .tenWins: "Win 10 multiplayer matches."
        case .perfectRound: "Answer all 10 quiz questions correctly."
        case .onARoll: "Win 3 multiplayer matches in a row."
        case .memoryMaster: "Complete a memory set without a mismatch."
        case .wordWizard: "Win 5 language challenges."
        case .logicExpert: "Complete 10 hard reasoning sets."
        case .explorer: "Finish a challenge in all 5 categories."
        case .comeback: "Win after trailing at the halfway point."
        case .campusChampion: "Win the Campus Cup tournament."
        }
    }

    var icon: String {
        switch self {
        case .firstWin: "trophy"
        case .quickThinker: "bolt"
        case .curiousMind: "magnifyingglass"
        case .tenWins: "10.circle"
        case .perfectRound: "checkmark.seal"
        case .onARoll: "flame"
        case .memoryMaster: "square.stack.3d.up"
        case .wordWizard: "book"
        case .logicExpert: "puzzlepiece"
        case .explorer: "globe"
        case .comeback: "arrow.uturn.up"
        case .campusChampion: "crown"
        }
    }

    // Win badges need multiplayer; the rest can also be earned in practice.
    var earnableInPractice: Bool {
        switch self {
        case .quickThinker, .curiousMind, .perfectRound, .memoryMaster, .logicExpert, .explorer: true
        default: false
        }
    }
}

// A badge with the player's progress towards it.
struct BadgeProgress: Identifiable, Hashable {
    let badge: BadgeID
    var current: Int
    var target: Int

    var id: String { badge.id }
    var isEarned: Bool { current >= target }
    // Only badges with a count show progress, e.g. 7/10.
    var showsProgress: Bool { target > 1 && !isEarned }
}

enum HistoryMode: String, Hashable, CaseIterable {
    case multiplayer, bot, tournament, memory, language, creativity, quiz

    var title: String {
        switch self {
        case .multiplayer: "Multiplayer"
        case .bot: "Atlas bot"
        case .tournament: "Tournament"
        case .memory: "Memory"
        case .language: "Language"
        case .creativity: "Creativity"
        case .quiz: "Practice quiz"
        }
    }

    var icon: String {
        switch self {
        case .multiplayer: "person.2"
        case .bot: "cpu"
        case .tournament: "trophy"
        case .memory: "square.stack.3d.up"
        case .language: "book"
        case .creativity: "lightbulb"
        case .quiz: "list.bullet.rectangle"
        }
    }

    var isPractice: Bool { self != .multiplayer && self != .tournament }
}

// One finished game in the history.
struct HistoryEntry: Identifiable, Hashable {
    let id: String
    var title: String
    var mode: HistoryMode
    var category: CategoryToken
    // e.g. "2nd of 4"; practice games use "Practice".
    var placement: String
    var points: Int
    var correct: Int
    var total: Int
    var xp: Int
    var date: Date
    var isPersonalBest = false
    var standings: [MatchStanding] = []

    var accuracy: Int { total == 0 ? 0 : Int((Double(correct) / Double(total) * 100).rounded()) }
}

// The numbers at the top of the history screen.
struct WeekSummary: Hashable {
    var matches: Int
    var winRate: Int
    var accuracy: Int
}
