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
                        allowSpectators: settings.allowSpectators)
    }
}
