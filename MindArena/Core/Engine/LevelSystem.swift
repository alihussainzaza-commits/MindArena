//
//  LevelSystem.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import Foundation

// Works out a player's level and title from their total XP, and how far they
// are through the current level.
enum LevelSystem {
    // Total XP needed to reach each level. First value is Level 1.
    static let thresholds: [Int] = [0, 100, 300, 600, 1000, 1500, 2100, 3000,
                                    4000, 5200, 6600, 8200]

    // The level a given total XP falls into.
    static func level(for totalXP: Int) -> Int {
        var level = 1
        for (index, threshold) in thresholds.enumerated() where totalXP >= threshold {
            level = index + 1
        }
        return level
    }

    // Every level has its own title, e.g. "Curious Challenger".
    static func title(forLevel level: Int) -> String { reward(forLevel: level).title }

    // Levels below 1 or above the last one get the closest reward.
    static func reward(forLevel level: Int) -> LevelReward {
        LevelReward(rawValue: min(max(level, 1), thresholds.count)) ?? .newcomer
    }

    // How much more XP is needed to reach the next level (0 at the top).
    static func xpToNextLevel(fromTotalXP totalXP: Int) -> Int {
        let level = level(for: totalXP)
        guard level < thresholds.count else { return 0 }
        return thresholds[level] - totalXP
    }

    // Progress through the current level, from 0 to 1.
    static func progressInLevel(fromTotalXP totalXP: Int) -> Double {
        let level = level(for: totalXP)
        guard level < thresholds.count else { return 1 }
        let floor = thresholds[level - 1]
        let ceiling = thresholds[level]
        let span = ceiling - floor
        guard span > 0 else { return 1 }
        return Double(totalXP - floor) / Double(span)
    }

    // One line summary, e.g. "Level 7 · Curious Challenger · 2,460 XP · 540 XP to Level 8".
    static func summaryLine(forTotalXP totalXP: Int) -> String {
        let level = level(for: totalXP)
        let title = title(forLevel: level)
        let xp = totalXP.formatted()
        let toNext = xpToNextLevel(fromTotalXP: totalXP)
        if toNext > 0 {
            return "Level \(level) · \(title) · \(xp) XP · \(toNext.formatted()) XP to Level \(level + 1)"
        }
        return "Level \(level) · \(title) · \(xp) XP"
    }
}

// What a player gets at each level: a title, a badge and something new to use.
// The raw value is the level. The unlocks are extra ways to play or looks,
// never more points in a match.
enum LevelReward: Int, CaseIterable, Identifiable {
    case newcomer = 1, rookie, quickLearner, problemSolver, sharpThinker, puzzleBreaker
    case curiousChallenger, deepThinker, arenaStrategist, grandTactician, mastermind, arenaMaster

    var id: Int { rawValue }
    var level: Int { rawValue }
    var xpNeeded: Int { LevelSystem.thresholds[rawValue - 1] }

    var title: String {
        switch self {
        case .newcomer: "Newcomer"
        case .rookie: "Rising Rookie"
        case .quickLearner: "Quick Learner"
        case .problemSolver: "Problem Solver"
        case .sharpThinker: "Sharp Thinker"
        case .puzzleBreaker: "Puzzle Breaker"
        case .curiousChallenger: "Curious Challenger"
        case .deepThinker: "Deep Thinker"
        case .arenaStrategist: "Arena Strategist"
        case .grandTactician: "Grand Tactician"
        case .mastermind: "Mastermind"
        case .arenaMaster: "MindArena Master"
        }
    }

    // The picture on the level's badge.
    var icon: String {
        switch self {
        case .newcomer: "leaf.fill"
        case .rookie: "figure.walk"
        case .quickLearner: "book.fill"
        case .problemSolver: "key.fill"
        case .sharpThinker: "scope"
        case .puzzleBreaker: "puzzlepiece.fill"
        case .curiousChallenger: "binoculars.fill"
        case .deepThinker: "brain.head.profile"
        case .arenaStrategist: "map.fill"
        case .grandTactician: "shield.lefthalf.filled"
        case .mastermind: "sparkles"
        case .arenaMaster: "crown.fill"
        }
    }

    var unlockTitle: String {
        switch self {
        case .newcomer: "The arena"
        case .rookie: "Green background"
        case .quickLearner: "Friend rooms"
        case .problemSolver: "Marathon mix"
        case .sharpThinker: "Avatar colours"
        case .puzzleBreaker: "Bigger friend rooms"
        case .curiousChallenger: "Ocean background"
        case .deepThinker: "Speed round"
        case .arenaStrategist: "Your own match rules"
        case .grandTactician: "Violet and Rose backgrounds"
        case .mastermind: "Gold ring"
        case .arenaMaster: "Master's crown"
        }
    }

    var unlockDetail: String {
        switch self {
        case .newcomer: "Quick mixes, mini-games, Atlas, rooms and tournaments."
        case .rookie: "Pick it in Appearance & preferences."
        case .quickLearner: "Open a private room for up to 4 players and invite friends with a code."
        case .problemSolver: "20 random questions in a row, in every category."
        case .sharpThinker: "Choose the colour of your avatar in Account details."
        case .puzzleBreaker: "Up to 8 players in your friend rooms."
        case .curiousChallenger: "Pick it in Appearance & preferences."
        case .deepThinker: "Random questions with half the time to answer."
        case .arenaStrategist: "Choose a quiz and the answer timer in your friend rooms."
        case .grandTactician: "Pick them in Appearance & preferences."
        case .mastermind: "A gold ring around your avatar, also in lobbies."
        case .arenaMaster: "A crown next to your name in every lobby."
        }
    }

    func isUnlocked(atLevel level: Int) -> Bool { level >= rawValue }
}

// How many people fit in a player's friend room. The host counts too.
enum FriendRoom {
    static func playerLimits(atLevel level: Int) -> [Int] {
        guard LevelReward.quickLearner.isUnlocked(atLevel: level) else { return [] }
        return LevelReward.puzzleBreaker.isUnlocked(atLevel: level) ? [2, 4, 6, 8] : [2, 4]
    }

    // Puts anything that isn't unlocked yet back to normal before the room is made.
    static func allowed(_ settings: RoomSettings, atLevel level: Int) -> RoomSettings? {
        guard let most = playerLimits(atLevel: level).last else { return nil }
        var settings = settings
        settings.visibility = .private
        settings.hostPlays = true
        settings.playerLimit = min(settings.playerLimit, most)
        if !LevelReward.arenaStrategist.isUnlocked(atLevel: level) {
            settings.timerSeconds = RoomSettings().timerSeconds
            if let quiz = settings.quiz, !quiz.isRandomMix { settings.quiz = .randomMix(quiz.category) }
        }
        return settings
    }
}
