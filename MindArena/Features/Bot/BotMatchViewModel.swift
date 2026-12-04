//
//  BotMatchViewModel.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import SwiftUI

// Runs a practice match against Atlas. Atlas answers after a delay and is right
// more often at higher levels; the level moves with the player's answers.
@MainActor
@Observable
final class BotMatchViewModel {
    let setup: BotSetup
    private(set) var questions: [LiveQuestion]
    private(set) var index = 0
    private(set) var timeLeft: Int
    private(set) var phase: AnswerPhase = .choosing
    var selected: Int?
    private(set) var playerScore = 0
    private(set) var atlasScore = 0
    private(set) var correctCount = 0
    private(set) var adaptive: AdaptiveDifficulty
    private(set) var mood: BotMood = .thinking
    private(set) var atlasAnswered = false
    private(set) var result: BotMatchResult?

    // Atlas's plan for the current question.
    private var atlasDelay: Double = 8
    private var atlasCorrect = true

    private let service: ProgressServiceProtocol

    init(setup: BotSetup, service: ProgressServiceProtocol? = nil) {
        self.setup = setup
        self.questions = Array(SeedData.liveQuestions.prefix(setup.questionCount))
        self.timeLeft = setup.timerSeconds
        self.adaptive = AdaptiveDifficulty(start: setup.start.startingDifficulty)
        self.service = service ?? MockProgressService.shared
        planAtlasAnswer()
    }

    var question: LiveQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    var isLastQuestion: Bool { index >= questions.count - 1 }
    var level: Difficulty { adaptive.level }

    // Ticks once a second while the question is open.
    func run() async {
        while result == nil && !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            guard phase == .choosing else { continue }
            timeLeft = max(timeLeft - 1, 0)
            let elapsed = Double(setup.timerSeconds - timeLeft)
            if !atlasAnswered && elapsed >= atlasDelay {
                atlasAnswers(secondsTaken: elapsed)
            }
            if timeLeft == 0 {
                phase = .timedOut
                selected = nil
                adaptive.record(isCorrect: false)
                if !atlasAnswered { atlasAnswers(secondsTaken: elapsed) }
            }
        }
    }

    func select(_ choice: Int) {
        guard phase == .choosing else { return }
        selected = choice
    }

    func submit() {
        guard phase == .choosing, let choice = selected, let question else { return }
        let isCorrect = choice == question.correctIndex
        let points = ScoringEngine.points(difficulty: level, isCorrect: isCorrect,
                                          secondsTaken: Double(setup.timerSeconds - timeLeft))
        playerScore += points
        if isCorrect { correctCount += 1 }
        adaptive.record(isCorrect: isCorrect)
        phase = .locked(choice: choice, points: points)
        // Atlas finishes its answer once the player's answer is locked.
        if !atlasAnswered { atlasAnswers(secondsTaken: atlasDelay) }
    }

    func nextQuestion() async {
        guard !isLastQuestion else {
            await finish()
            return
        }
        index += 1
        timeLeft = setup.timerSeconds
        phase = .choosing
        selected = nil
        planAtlasAnswer()
    }

    // MARK: Atlas

    private func planAtlasAnswer() {
        atlasAnswered = false
        mood = .thinking
        let range = BotProfile.responseRange(for: level)
        atlasDelay = min(Double.random(in: range), Double(setup.timerSeconds - 1))
        atlasCorrect = Double.random(in: 0...1) < BotProfile.accuracy(for: level)
    }

    private func atlasAnswers(secondsTaken: Double) {
        atlasAnswered = true
        atlasScore += ScoringEngine.points(difficulty: level, isCorrect: atlasCorrect, secondsTaken: secondsTaken)
        mood = atlasCorrect ? .happy : .defeated
    }

    // Practice always gives 60 XP and never changes the multiplayer rank.
    private func finish() async {
        let finished = BotMatchResult(playerScore: playerScore, atlasScore: atlasScore,
                                      correct: correctCount, total: questions.count,
                                      xpEarned: 60, finalDifficulty: level)
        await service.saveBotMatch(finished, category: setup.category)
        mood = finished.playerWon ? .defeated : .happy
        result = finished
    }
}
