//
//  LiveGameService.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import Foundation

// Questions and connection checks for a live match.
protocol LiveGameServiceProtocol: Sendable {
    func questions(for room: GameRoom) async -> [LiveQuestion]
    // Returns true if the player got back into the room.
    func reconnect(to room: GameRoom, attempt: Int) async -> Bool
}

// MARK: - Test version

struct MockLiveGameService: LiveGameServiceProtocol {
    func questions(for room: GameRoom) async -> [LiveQuestion] {
        Array(SeedData.liveQuestions.prefix(max(room.questionCount, 1)))
    }

    // The first two attempts fail and the third works, so every screen can be seen.
    func reconnect(to room: GameRoom, attempt: Int) async -> Bool {
        try? await Task.sleep(for: .seconds(1))
        return attempt >= 3
    }
}
