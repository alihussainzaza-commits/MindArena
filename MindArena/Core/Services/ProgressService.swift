//
//  ProgressService.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import Foundation

// Badges and match history for the progress screens.
protocol ProgressServiceProtocol: Sendable {
    func badges() async -> [BadgeProgress]
    func history() async -> [HistoryEntry]
    func weekSummary() async -> WeekSummary
    // Saves a finished bot match so it shows in the practice history.
    func saveBotMatch(_ result: BotMatchResult, category: CategoryToken) async
    // Saves a finished multiplayer or tournament match for the player.
    // Returns the badges it unlocked so the results screen can show them,
    // or nil if it wasn't saved (e.g. already saved before).
    func saveRoomMatch(_ result: MatchResult, room: GameRoom) async -> [BadgeUnlock]?
    // Gives the champion reward for any tournament the player won. Returns the xp added.
    @discardableResult
    func claimChampionRewards() async -> Int
}

// MARK: - Test version

// Keeps history in memory so a bot match played now shows up in the lists.
@MainActor
final class MockProgressService: ProgressServiceProtocol {
    static let shared = MockProgressService()

    private var entries = SeedData.historyEntries

    func badges() async -> [BadgeProgress] { SeedData.badgeProgress }

    func history() async -> [HistoryEntry] {
        entries.sorted { $0.date > $1.date }
    }

    func weekSummary() async -> WeekSummary { SeedData.weekSummary }

    func saveBotMatch(_ result: BotMatchResult, category: CategoryToken) async {
        entries.append(HistoryEntry(id: UUID().uuidString, title: "Atlas bot", mode: .bot,
                                    category: category, placement: "Practice",
                                    points: result.playerScore, correct: result.correct,
                                    total: result.total, xp: result.xpEarned, date: .now))
    }

    func saveRoomMatch(_ result: MatchResult, room: GameRoom) async -> [BadgeUnlock]? { nil }

    func claimChampionRewards() async -> Int { 0 }
}
