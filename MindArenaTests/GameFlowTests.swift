//
//  GameFlowTests.swift
//  MindArenaTests
//
//  Created by Mohamed Naeem Marhoon on 31/12/2026.
//

import Foundation
import Testing
@testable import MindArena

// Leaving, answering and showing the result on the question screens.
@MainActor
struct GameFlowTests {
    // The leave sheet says what really happens in each mode.
    @Test func leaveMessageFollowsTheMode() {
        #expect(LeaveGameSheet.liveRoomMessage(isLive: true).contains("can't come back"))
        #expect(LeaveGameSheet.liveRoomMessage(isLive: false) == "This match won't be saved.")
    }

    // MARK: Tap twice to answer

    private func quiz() async -> QuizPracticeViewModel {
        let model = QuizPracticeViewModel(quiz: SeedData.quizzes[0], difficulty: .medium, service: MockQuizPracticeService())
        await model.load()
        return model
    }

    @Test func secondTapOnTheSameAnswerSends() async {
        let model = await quiz()
        model.tap(1)
        #expect(model.selected == 1)
        #expect(model.phase == .choosing)
        // Another answer only moves the pick.
        model.tap(2)
        #expect(model.selected == 2)
        #expect(model.phase == .choosing)
        model.tap(2)
        #expect(model.phase != .choosing)
    }

    @Test func answerIsNeverSentTwice() async {
        let model = await quiz()
        model.tap(0)
        model.tap(0)
        let score = model.score
        let phase = model.phase
        model.tap(0)
        model.tap(1)
        model.submit()
        #expect(model.score == score)
        #expect(model.phase == phase)
    }

    @Test func pickWithoutConfirmIsNoAnswerWhenTimeRunsOut() async {
        let model = await quiz()
        #expect(model.hasTimer)
        model.tap(model.question?.correctIndex ?? 0)
        for _ in 0..<200 where model.phase == .choosing { model.tick() }
        #expect(model.phase == .timedOut)
        #expect(model.score == 0)
    }

    // MARK: The result replaces the other answers

    @Test func wrongKeepsThePlayersAnswerAndTheRightOne() {
        let phase = AnswerPhase.locked(choice: 3, points: 0)
        #expect(phase.keptAnswers(correct: 1) == [3, 1])
        #expect(phase.outcome(correct: 1, timedOutMessage: "") == .wrong)
    }

    @Test func rightKeepsOnlyThePlayersAnswer() {
        let phase = AnswerPhase.locked(choice: 2, points: 400)
        #expect(phase.keptAnswers(correct: 2) == [2])
        #expect(phase.outcome(correct: 2, timedOutMessage: "") == .correct(points: 400))
    }

    @Test func timesUpKeepsOnlyTheRightAnswer() {
        #expect(AnswerPhase.timedOut.keptAnswers(correct: 0) == [0])
        #expect(AnswerPhase.timedOut.outcome(correct: 0, timedOutMessage: "No answer") == .timedOut(message: "No answer"))
    }

    @Test func choosingKeepsEverythingAndHasNoResult() {
        #expect(AnswerPhase.choosing.keptAnswers(correct: 0).isEmpty)
        #expect(AnswerPhase.choosing.outcome(correct: 0, timedOutMessage: "") == nil)
    }

    // The stage of an old question never leaks into the new one.
    @Test func revealStageBelongsToItsQuestion() {
        let state = RevealState(questionID: "q1", stage: .done)
        #expect(state.stage(for: "q1") == .done)
        #expect(state.stage(for: "q2") == .choosing)
    }

    // MARK: How long the result shows in a live room

    @Test func newRoomsShowTheResultForFiveSeconds() {
        #expect(RoomSettings().resultSeconds == 5)
        #expect(RoomSettings.resultOptions == [3, 5, 8, 10])
    }

    @Test func resultSecondsAreSavedAndLoaded() throws {
        var room = SeedData.rooms[0]
        room.resultSeconds = 8
        let data = FirestoreRoomService.encode(room)
        #expect(data["resultSeconds"] as? Int == 8)
        let loaded = try #require(FirestoreRoomService.decodeRoom(data, id: room.id))
        #expect(loaded.resultSeconds == 8)
    }

    @Test func oldRoomsWithoutTheSettingUseThreeSeconds() throws {
        var data = FirestoreRoomService.encode(SeedData.rooms[0])
        data["resultSeconds"] = nil
        let loaded = try #require(FirestoreRoomService.decodeRoom(data, id: "old"))
        #expect(loaded.resultSeconds == 3)
    }

    @Test func sampleRoomKeepsTheChosenTime() async throws {
        var settings = RoomSettings()
        settings.name = "Test room"
        settings.quiz = SeedData.quizzes[0]
        settings.resultSeconds = 10
        let room = try await MockRoomService().createRoom(settings, hostName: "Host")
        #expect(room.resultSeconds == 10)
    }

    // MARK: Atlas header

    @Test func meterShowsLevelAndStreak() {
        var adaptive = AdaptiveDifficulty(start: .medium)
        #expect(DifficultyMeter(adaptive).bars == 2)
        adaptive.record(isCorrect: true)
        adaptive.record(isCorrect: true)
        let meter = DifficultyMeter(adaptive)
        #expect(meter.filledDots == 2)
        #expect(!meter.isWarning)
        #expect(meter.accessibilityText == "Medium. 2 right in a row, 1 more makes it harder.")
    }

    @Test func oneMissWarnsOnTheFirstDot() {
        var adaptive = AdaptiveDifficulty(start: .medium)
        adaptive.record(isCorrect: false)
        let meter = DifficultyMeter(adaptive)
        #expect(meter.isWarning)
        #expect(meter.filledDots == 0)
    }

    @Test func thirdDotShowsFullWhenTheLevelGoesUp() {
        var adaptive = AdaptiveDifficulty(start: .easy)
        for _ in 0..<3 { adaptive.record(isCorrect: true) }
        // The streak is already 0, so the view passes justRaised for a moment.
        #expect(DifficultyMeter(adaptive).filledDots == 0)
        let raised = DifficultyMeter(adaptive, justRaised: true)
        #expect(raised.filledDots == 3)
        #expect(raised.bars == 2)
    }

    @Test func noPromiseAtTheTopOrBottom() {
        var hard = AdaptiveDifficulty(start: .hard)
        hard.record(isCorrect: true)
        #expect(DifficultyMeter(hard).filledDots == 0)
        #expect(DifficultyMeter(hard).accessibilityText == "Hard, the top level.")
        var easy = AdaptiveDifficulty(start: .easy)
        easy.record(isCorrect: false)
        #expect(!DifficultyMeter(easy).isWarning)
    }
}
