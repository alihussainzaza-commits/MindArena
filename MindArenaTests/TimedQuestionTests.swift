//
//  TimedQuestionTests.swift
//  MindArenaTests
//
//  Created by Abdullah Abuhassira on 22/12/2026.
//

import Foundation
import Testing
@testable import MindArena

// A live room without Firestore, so the tests can move the host around.
@MainActor
private final class FakeRoomService: RoomServiceProtocol {
    var saved: [RoomAnswer] = []
    private(set) var submitted: [RoomAnswer] = []
    private(set) var leftPlayers: [String] = []
    private var onChange: ((GameRoom) -> Void)?

    let syncsLive = true

    func update(_ room: GameRoom) { onChange?(room) }

    func listen(to room: GameRoom, onChange: @escaping (GameRoom) -> Void) -> RoomListener {
        self.onChange = onChange
        return RoomListener {}
    }
    func questions(for room: GameRoom) async -> [LiveQuestion] { Array(SeedData.liveQuestions.prefix(3)) }
    func savedAnswers(of playerID: String, in room: GameRoom) async -> [RoomAnswer] { saved }
    func submit(_ answer: RoomAnswer, in room: GameRoom) async -> Bool {
        submitted.append(answer)
        return true
    }
    func markLeft(playerID: String, in room: GameRoom) async { leftPlayers.append(playerID) }

    // Not needed here.
    func openRooms() async -> [GameRoom] { [] }
    func room(withCode code: String) async throws -> GameRoom { throw RoomJoinError.notFound }
    func result(for room: GameRoom) async -> MatchResult { await MockRoomService().result(for: room) }
    func answerReview(for room: GameRoom) async -> [AnswerReviewItem] { [] }
    func hostDashboard() async -> HostDashboard { await MockRoomService().hostDashboard() }
    func publishedQuizzes() async -> [QuizSummary] { [] }
    func createRoom(_ settings: RoomSettings, hostName: String) async throws -> GameRoom { throw RoomJoinError.notFound }
    func join(_ room: GameRoom, as player: RoomPlayer) async throws -> GameRoom { room }
    func setReady(_ isReady: Bool, playerID: String, in room: GameRoom) async {}
    // Like Firestore without a connection: it doesn't come back by itself.
    var isOffline = false
    func leave(_ room: GameRoom, playerID: String) async {
        while isOffline { try? await Task.sleep(for: .milliseconds(50)) }
    }
    func remove(playerID: String, from room: GameRoom) async {}
    func start(_ room: GameRoom) async {}
    func close(_ room: GameRoom) async {}
    func showQuestion(_ index: Int, in room: GameRoom) async {}
    func pause(_ room: GameRoom) async {}
    func resume(_ room: GameRoom) async {}
    func hostReturned(droppedAt: Date, to room: GameRoom) async {}
}

@MainActor
struct TimedQuestionTests {
    private let service = FakeRoomService()

    @Test func leavingTheLobbyWorksWithoutAConnection() async {
        service.isOffline = true
        let lobby = RoomLobbyViewModel(room: liveRoom(), service: service)
        let start = Date.now
        await lobby.leave()
        #expect(lobby.isLeaving)
        #expect(Date.now.timeIntervalSince(start) < 5)
        service.isOffline = false
    }

    private func liveRoom(timer: Int = 20) -> GameRoom {
        GameRoom(id: "unit-test", code: "TEST42", name: "Test", hostName: "Host", quizTitle: "Quiz",
                 category: .reasoning, questionCount: 3, timerSeconds: timer, maxPlayers: 4, status: .live,
                 players: [RoomPlayer(id: "me", nickname: "Me", level: 1)],
                 questionStartedAt: ServerClock.now)
    }

    private func model(_ room: GameRoom) -> TimedQuestionViewModel {
        TimedQuestionViewModel(room: room, link: RoomMatchLink(room: room, playerID: "me", service: service))
    }

    // Lets the game loop tick for a moment.
    private func play(_ model: TimedQuestionViewModel, for time: Duration = .milliseconds(700)) async {
        let loop = Task { await model.run() }
        try? await Task.sleep(for: time)
        loop.cancel()
    }

    @Test func roomWithNoTimerDoesNotTimeOut() async {
        let model = model(liveRoom(timer: 0))
        await model.load()
        await play(model)
        #expect(!model.hasTimer)
        #expect(model.phase == .choosing)
    }

    @Test func reopeningTheAppKeepsTheScoreAndTheAnswer() async {
        service.saved = [RoomAnswer(playerID: "me", questionIndex: 0, choice: 2, isCorrect: true, points: 450, secondsTaken: 3)]
        let model = model(liveRoom())
        await model.load()
        #expect(model.score == 450)
        #expect(model.phase == .locked(choice: 2, points: 450))
    }

    @Test func answerIsSavedToTheQuestionOnScreen() async {
        let room = liveRoom()
        let model = model(room)
        await model.load()
        model.select(1)
        model.submit()
        // The host moves on before the answer has been sent.
        var next = room
        next.currentQuestion = 2
        service.update(next)
        try? await Task.sleep(for: .milliseconds(200))
        #expect(service.submitted.map(\.questionIndex) == [0])
    }

    @Test func leavingMidGameMarksThePlayerAsLeftOnce() async {
        let model = model(liveRoom())
        await model.load()
        model.leave()
        model.leave()
        try? await Task.sleep(for: .milliseconds(200))
        #expect(service.leftPlayers == ["me"])
    }

    @Test func seatGivenUpByTheHostCannotCarryOn() async {
        let room = liveRoom()
        let model = model(room)
        await model.load()
        var updated = room
        updated.players[0].connection = .left
        service.update(updated)
        await play(model)
        #expect(model.connection == .expired)
    }

    @Test func connectionCanDropAgainOnTheBackInScreen() async {
        let model = TimedQuestionViewModel(room: liveRoom())
        await model.load()
        model.simulateConnectionDrop()
        await model.tryReconnectNow()
        await model.tryReconnectNow()
        #expect(model.connection == .rejoined)
        model.simulateConnectionDrop()
        #expect(model.connection == .reconnecting(attempt: 1))
    }
}
