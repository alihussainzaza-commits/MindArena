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
