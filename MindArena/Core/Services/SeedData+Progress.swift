//
//  SeedData+Progress.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import Foundation

extension SeedData {
    private static func daysAgo(_ days: Double, hour: Double = 0) -> Date {
        Date.now.addingTimeInterval(-(days * 24 + hour) * 3600)
    }

    // Alex has 3 of 12: First Win, Quick Thinker and the Curious Mind badge is close.
    static let badgeProgress: [BadgeProgress] = [
        BadgeProgress(badge: .firstWin, current: 1, target: 1),
        BadgeProgress(badge: .quickThinker, current: 5, target: 5),
        BadgeProgress(badge: .curiousMind, current: 5, target: 5),
        BadgeProgress(badge: .tenWins, current: 7, target: 10),
        BadgeProgress(badge: .perfectRound, current: 0, target: 1),
        BadgeProgress(badge: .onARoll, current: 1, target: 3),
        BadgeProgress(badge: .memoryMaster, current: 0, target: 1),
        BadgeProgress(badge: .wordWizard, current: 2, target: 5),
        BadgeProgress(badge: .logicExpert, current: 4, target: 10),
        BadgeProgress(badge: .explorer, current: 3, target: 5),
        BadgeProgress(badge: .comeback, current: 0, target: 1),
        BadgeProgress(badge: .campusChampion, current: 0, target: 1)
    ]

    static let historyEntries: [HistoryEntry] = [
        HistoryEntry(id: "h1", title: "Mind Sprint", mode: .multiplayer, category: .reasoning,
                     placement: "2nd of 4", points: 1240, correct: 8, total: 10, xp: 180,
                     date: daysAgo(0, hour: 3),
                     standings: [
                        MatchStanding(id: "sam", place: 1, name: "Sam Patel", points: 1380),
                        MatchStanding(id: "alex", place: 2, name: "Alex Morgan", points: 1240, isCurrentUser: true),
                        MatchStanding(id: "jo", place: 3, name: "Jo Chen", points: 1090),
                        MatchStanding(id: "lee", place: 4, name: "Lee Kim", points: 980)
                     ]),
        HistoryEntry(id: "h2", title: "Atlas bot", mode: .bot, category: .reasoning,
                     placement: "Practice", points: 1240, correct: 8, total: 10, xp: 60,
                     date: daysAgo(1)),
        HistoryEntry(id: "h3", title: "Memory Match", mode: .multiplayer, category: .memory,
                     placement: "1st of 6", points: 900, correct: 8, total: 8, xp: 220,
                     date: daysAgo(2), isPersonalBest: true,
                     standings: [
                        MatchStanding(id: "alex", place: 1, name: "Alex Morgan", points: 900, isCurrentUser: true),
                        MatchStanding(id: "mia", place: 2, name: "Mia Torres", points: 820)
                     ]),
        HistoryEntry(id: "h4", title: "Word Masters", mode: .multiplayer, category: .language,
                     placement: "3rd of 4", points: 760, correct: 7, total: 12, xp: 120,
                     date: daysAgo(3)),
        HistoryEntry(id: "h5", title: "Atlas bot", mode: .bot, category: .general,
                     placement: "Practice", points: 980, correct: 7, total: 10, xp: 60,
                     date: daysAgo(4)),
        HistoryEntry(id: "h6", title: "Memory set", mode: .memory, category: .memory,
                     placement: "Practice", points: 300, correct: 2, total: 2, xp: 60,
                     date: daysAgo(5)),
        HistoryEntry(id: "h7", title: "World Tour", mode: .multiplayer, category: .general,
                     placement: "1st of 4", points: 1100, correct: 9, total: 10, xp: 200,
                     date: daysAgo(6))
    ]

    static let weekSummary = WeekSummary(matches: 12, winRate: 67, accuracy: 78)
}
