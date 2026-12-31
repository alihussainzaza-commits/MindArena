//
//  RoomService.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import Foundation

// Everything the room screens need. The views only talk to this, so we can
// switch to Firestore later without changing the UI.
protocol RoomServiceProtocol: Sendable {
    func openRooms() async -> [GameRoom]
    func room(withCode code: String) async throws -> GameRoom
    func result(for room: GameRoom) async -> MatchResult
    func answerReview(for room: GameRoom) async -> [AnswerReviewItem]

    // Host side
    func hostDashboard() async -> HostDashboard
    func publishedQuizzes() async -> [QuizSummary]
    func createRoom(_ settings: RoomSettings, hostName: String) async throws -> GameRoom

    // Live lobby. When syncsLive is false (sample data) the screens
    // fake other players themselves.
    var syncsLive: Bool { get }
    func join(_ room: GameRoom, as player: RoomPlayer) async throws -> GameRoom
    func setReady(_ isReady: Bool, playerID: String, in room: GameRoom) async
    func leave(_ room: GameRoom, playerID: String) async
    func remove(playerID: String, from room: GameRoom) async
    // The player was away for more than 45 s. Their points stay in the standings.
    func markLeft(playerID: String, in room: GameRoom) async
    func start(_ room: GameRoom) async
    func close(_ room: GameRoom) async
    func listen(to room: GameRoom, onChange: @escaping (GameRoom) -> Void) -> RoomListener

    // Live match. The host's device moves everyone through the questions.
    func questions(for room: GameRoom) async -> [LiveQuestion]
    func showQuestion(_ index: Int, in room: GameRoom) async
    func pause(_ room: GameRoom) async
    func resume(_ room: GameRoom) async
    // The host was offline for a moment, so the timer carries on from where it stopped.
    func hostReturned(droppedAt: Date, to room: GameRoom) async
    // False when the server refused it: too late, or already answered.
    func submit(_ answer: RoomAnswer, in room: GameRoom) async -> Bool
    // What the player already answered, for coming back after the app was closed.
    func savedAnswers(of playerID: String, in room: GameRoom) async -> [RoomAnswer]
}

// Returned by listen(to:). Call stop() when the screen is done with the room.
final class RoomListener {
    private var onStop: (() -> Void)?

    init(onStop: @escaping () -> Void) {
        self.onStop = onStop
    }

    func stop() {
        onStop?()
        onStop = nil
    }
}

// MARK: - Test version

// Returns the sample rooms. Some codes give an error so we can test each one:
// FULL01 = full, LIVE01 = already started, SHUT01 = closed, any other code = not found.
struct MockRoomService: RoomServiceProtocol {
    func openRooms() async -> [GameRoom] {
        try? await Task.sleep(for: .milliseconds(250))
        return SeedData.rooms.filter { $0.visibility == .public && $0.status == .lobby }
    }

    func room(withCode code: String) async throws -> GameRoom {
        try await Task.sleep(for: .milliseconds(300))
        switch code.uppercased() {
        case "FULL01": throw RoomJoinError.full
        case "LIVE01": throw RoomJoinError.alreadyStarted
        case "SHUT01": throw RoomJoinError.closed
        default:
            guard let room = SeedData.rooms.first(where: { $0.code == code.uppercased() }) else {
                throw RoomJoinError.notFound
            }
            return room
        }
    }

    func result(for room: GameRoom) async -> MatchResult {
        SeedData.sampleResult(for: room)
    }

    func answerReview(for room: GameRoom) async -> [AnswerReviewItem] {
        SeedData.sampleReview
    }

    func hostDashboard() async -> HostDashboard {
        SeedData.hostDashboard
    }

    // Only published quizzes can be used in rooms. In the sample data that's all of them.
    func publishedQuizzes() async -> [QuizSummary] {
        SeedData.quizzes
    }

    func createRoom(_ settings: RoomSettings, hostName: String) async throws -> GameRoom {
        try await Task.sleep(for: .milliseconds(300))
        guard let quiz = settings.quiz else { throw RoomJoinError.notFound }
        return GameRoom(id: UUID().uuidString, code: GameRoom.makeCode(),
                        name: settings.name.trimmingCharacters(in: .whitespaces),
                        hostName: hostName, quizTitle: quiz.title, category: quiz.category,
                        questionCount: quiz.questionCount, timerSeconds: settings.timerSeconds,
                        maxPlayers: settings.playerLimit, visibility: settings.visibility,
                        shuffleAnswers: settings.shuffleAnswers,
                        allowSpectators: settings.allowSpectators,
                        startMode: settings.startMode, quizId: quiz.id, hostPlays: settings.hostPlays,
                        resultSeconds: settings.resultSeconds)
    }

    // Nothing is shared in the sample version, so these only change the local copy.
    var syncsLive: Bool { false }

    func join(_ room: GameRoom, as player: RoomPlayer) async throws -> GameRoom {
        var updated = room
        if !updated.players.contains(where: { $0.id == player.id }) {
            updated.players.insert(player, at: 0)
        }
        return updated
    }

    func setReady(_ isReady: Bool, playerID: String, in room: GameRoom) async {}
    func leave(_ room: GameRoom, playerID: String) async {}
    func remove(playerID: String, from room: GameRoom) async {}
    func markLeft(playerID: String, in room: GameRoom) async {}
    func start(_ room: GameRoom) async {}
    func close(_ room: GameRoom) async {}

    func listen(to room: GameRoom, onChange: @escaping (GameRoom) -> Void) -> RoomListener {
        RoomListener {}
    }

    func questions(for room: GameRoom) async -> [LiveQuestion] {
        await MockLiveGameService().questions(for: room)
    }

    func showQuestion(_ index: Int, in room: GameRoom) async {}
    func pause(_ room: GameRoom) async {}
    func resume(_ room: GameRoom) async {}
    func hostReturned(droppedAt: Date, to room: GameRoom) async {}
    func savedAnswers(of playerID: String, in room: GameRoom) async -> [RoomAnswer] { [] }
    func submit(_ answer: RoomAnswer, in room: GameRoom) async -> Bool { true }
}
