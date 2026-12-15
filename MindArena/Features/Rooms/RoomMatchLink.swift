//
//  RoomMatchLink.swift
//  MindArena
//
//  Created by Ali Hussain on 15/12/2026.
//

import Foundation
import Observation

// Connects a player's question screen to the live room, so the player
// follows the host: same question, same timer, pauses and the end.
@MainActor
@Observable
final class RoomMatchLink {
    private(set) var room: GameRoom
    let playerID: String

    private let service: RoomServiceProtocol
    private var listener: RoomListener?

    init(room: GameRoom, playerID: String, service: RoomServiceProtocol? = nil) {
        self.room = room
        self.playerID = playerID
        self.service = service ?? FirestoreRoomService()
    }

    isolated deinit {
        listener?.stop()
    }

    // Sample data has no shared room, so the screen runs on its own.
    var isLive: Bool { service.syncsLive }
    var isPaused: Bool { room.status == .paused }
    var isEnded: Bool { room.status == .ended || room.removedIDs.contains(playerID) }
    var questionIndex: Int { room.questionIndex }
    var timeLeft: Int { room.timeLeft() }

    var othersAnswered: Int {
        room.players.filter { $0.id != playerID && $0.hasAnswered }.count
    }

    func start() {
        guard isLive, listener == nil else { return }
        listener = service.listen(to: room) { [weak self] updated in
            self?.room = updated
        }
    }

    func questions() async -> [LiveQuestion] {
        await service.questions(for: room)
    }

    // Seconds since the current question started, on the server's clock.
    var secondsSinceStart: Double {
        guard let started = room.questionStartedAt else { return 0 }
        return max(ServerClock.now.timeIntervalSince(started), 0)
    }

    // The player left mid-game or their 45 s ran out. If offline, Firestore sends it once back online.
    func markLeft() {
        guard isLive else { return }
        let room = room
        let playerID = playerID
        Task { await service.markLeft(playerID: playerID, in: room) }
    }

    // Returns false if the server locked the answer out.
    func submit(choice: Int, isCorrect: Bool, points: Int, secondsTaken: Double) async -> Bool {
        let answer = RoomAnswer(playerID: playerID, questionIndex: room.questionIndex, choice: choice,
                                isCorrect: isCorrect, points: points, secondsTaken: secondsTaken)
        return await service.submit(answer, in: room)
    }
}
