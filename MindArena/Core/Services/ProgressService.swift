//
//  ProgressService.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import Foundation

// Badges and match history for the progress screens.
protocol ProgressServiceProtocol: Sendable {
    // Both throw when nothing could be loaded, so the screens can offer a retry.
    func badges() async throws -> [BadgeProgress]
    func history() async throws -> [HistoryEntry]
    // Every game of this week, for the weekly challenges. history() stops at 50 games.
    func weekHistory() async throws -> [HistoryEntry]
    // Saves a finished bot match so it shows in the practice history.
    // Returns the badges it unlocked, and throws if it couldn't be saved.
    func saveBotMatch(_ result: BotMatchResult, category: CategoryToken) async throws -> [BadgeUnlock]
    // Saves a finished multiplayer or tournament match for the player.
    // Returns the badges it unlocked so the results screen can show them,
    // or nil if it wasn't saved (e.g. already saved before).
    func saveRoomMatch(_ result: MatchResult, room: GameRoom) async -> [BadgeUnlock]?
    // Gives the champion reward for any tournament the player won. Returns the xp added.
    @discardableResult
    func claimChampionRewards() async -> Int
    // The xp saved on the profile, or nil if it couldn't be read.
    func totalXP() async -> Int?
}

extension ProgressServiceProtocol {
    // Test versions keep few games, so the normal history is enough.
    func weekHistory() async throws -> [HistoryEntry] {
        let week = Date.now.weekID
        return try await history().filter { $0.date.weekID == week }
    }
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

    func saveBotMatch(_ result: BotMatchResult, category: CategoryToken) async throws -> [BadgeUnlock] {
        guard !entries.contains(where: { $0.id == result.id }) else { return [] }
        entries.append(HistoryEntry(id: result.id, title: "Atlas bot", mode: .bot,
                                    category: category, placement: "Practice",
                                    points: result.playerScore, correct: result.correct,
                                    total: result.total, xp: result.xpEarned, date: .now))
        return []
    }

    func saveRoomMatch(_ result: MatchResult, room: GameRoom) async -> [BadgeUnlock]? { nil }

    func claimChampionRewards() async -> Int { 0 }

    func totalXP() async -> Int? { nil }
}
