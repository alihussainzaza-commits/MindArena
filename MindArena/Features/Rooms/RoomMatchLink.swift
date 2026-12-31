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
    // The host is playing too. LiveHostViewModel already looks after their connection.
    var isHost: Bool { !playerID.isEmpty && playerID == room.hostId }

    private let service: RoomServiceProtocol
    private var listener: RoomListener?
    // Tells us if the host's phone drops off.
    private let presence: RoomPresenceWatcher
    private(set) var isHostAway = false
    // The host's 45 s ran out, so the game is over.
    private(set) var isHostGone = false
    private var hostBackAt: Date?
    // Seconds the host has left to come back. Saved on every tick so the screen counts down.
    private(set) var hostSecondsLeft = TimedQuestionViewModel.reserveSeconds
    // "Sara lost connection" and the like, about the other people in the room.
    private var notices = ConnectionNotices()
    private var currentNotice: ConnectionNotices.Notice?
    var connectionNotice: ConnectionNotices.Notice? { isEnded ? nil : currentNotice }

    init(room: GameRoom, playerID: String, service: RoomServiceProtocol? = nil) {
        self.room = room
        self.playerID = playerID
        self.service = service ?? FirestoreRoomService()
        self.presence = RoomPresenceWatcher(roomId: room.id)
    }

    isolated deinit {
        listener?.stop()
        presence.stop()
    }

    // Sample data has no shared room, so the screen runs on its own.
    var isLive: Bool { service.syncsLive }
    var isPaused: Bool { room.status == .paused }
    var isEnded: Bool { room.status == .ended || isHostGone || room.removedIDs.contains(playerID) }
    var questionIndex: Int { room.questionIndex }
    var timeLeft: Int { room.timeLeft() }
    // Rooms with no timer wait for everyone, so time never runs out.
    var isTimeUp: Bool { room.hasTimer && timeLeft == 0 }
    // The host already gave this player's seat up (more than 45 s away).
    var isMarkedLeft: Bool { room.players.first { $0.id == playerID }?.connection == .left }

    var othersAnswered: Int {
        room.players.filter { $0.id != playerID && $0.hasAnswered }.count
    }

    func start() {
        guard isLive, listener == nil else { return }
        listener = service.listen(to: room) { [weak self] updated in
            self?.room = updated
        }
        presence.start()
    }

    // Called on every tick of the question screen.
    func checkHost() {
        guard !isHost else { return }
        guard room.status != .ended, !isHostGone else {
            isHostAway = false
            return
        }
        switch presence.connection(of: room.hostId) {
        case .left:
            isHostAway = false
            isHostGone = true
        case .disconnected:
            isHostAway = true
            hostBackAt = nil
            updateCountdown()
        default:
            guard isHostAway else { return }
            // Wait a second so the new timer arrives before the game carries on.
            let backAt = hostBackAt ?? .now
            hostBackAt = backAt
            if Date.now.timeIntervalSince(backAt) > 1 { isHostAway = false }
        }
    }

    // Called on every tick of the question screen, for players and a host who plays.
    func checkPlayers() {
        guard isLive else { return }
        let next = notices.update(entries: presence.entries, players: room.players, removedIDs: room.removedIDs,
                                  hostId: room.hostId, myId: playerID, isEnded: isEnded, now: ServerClock.now).first
        if next != currentNotice { currentNotice = next }
    }

    private func updateCountdown() {
        guard let droppedAt = presence.entries[room.hostId]?.disconnectedAt else { return }
        let away = Int(ServerClock.now.timeIntervalSince(droppedAt))
        let left = min(max(TimedQuestionViewModel.reserveSeconds - away, 0), TimedQuestionViewModel.reserveSeconds)
        if left != hostSecondsLeft { hostSecondsLeft = left }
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

    func savedAnswers() async -> [RoomAnswer] {
        guard isLive else { return [] }
        return await service.savedAnswers(of: playerID, in: room)
    }

    // Returns false if the server locked the answer out. The question number comes from
    // the player's screen, because the host may have moved on by the time this is sent.
    func submit(questionIndex: Int, choice: Int, isCorrect: Bool, points: Int, secondsTaken: Double) async -> Bool {
        let answer = RoomAnswer(playerID: playerID, questionIndex: questionIndex, choice: choice,
                                isCorrect: isCorrect, points: points, secondsTaken: secondsTaken)
        return await service.submit(answer, in: room)
    }
}
