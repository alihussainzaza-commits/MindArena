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
