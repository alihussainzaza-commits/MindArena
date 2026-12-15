//
//  BotMatchViewModel.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import SwiftUI

// Runs a practice match against Atlas. BotEngine decides how Atlas plays and
// learns from the player's answers; this class only runs the timer and the screen.
@MainActor
@Observable
final class BotMatchViewModel {
    let setup: BotSetup
    private(set) var questions: [LiveQuestion] = []
    private(set) var index = 0
    private(set) var timeLeft: Int
    private(set) var phase: AnswerPhase = .choosing
    var selected: Int?
    private(set) var playerScore = 0
    private(set) var atlasScore = 0
    private(set) var correctCount = 0
    private(set) var engine: BotEngine
    private(set) var mood: BotMood = .thinking
    private(set) var atlasAnswered = false
    private(set) var result: BotMatchResult?

    // Atlas's plan for the current question.
    private(set) var atlasPlan: BotEngine.Plan?
    private var generator = SystemRandomNumberGenerator()
    // The player's history, used to set the starting rating and find weak categories.
    private var history: [HistoryEntry] = []
    private var isPrepared = false
    private let pool: [LiveQuestion]

    private let service: ProgressServiceProtocol

    init(setup: BotSetup, service: ProgressServiceProtocol? = nil) {
        self.setup = setup
        self.pool = SeedData.liveQuestions
        self.timeLeft = setup.timerSeconds
        self.engine = BotEngine(start: setup.start.startingDifficulty)
        self.service = service ?? FirestoreProgressService()
        pickNextQuestion()
    }

    var totalQuestions: Int { min(setup.questionCount, pool.count) }
    var question: LiveQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    var isLastQuestion: Bool { index >= totalQuestions - 1 }
    var level: Difficulty { engine.level }
    var adaptive: AdaptiveDifficulty { engine.adaptive }

    // Reads the history once so Atlas starts at the player's real level for this category.
    private func prepare() async {
        guard !isPrepared else { return }
        isPrepared = true
        history = await service.history()
        engine = BotEngine(start: setup.start.startingDifficulty,
                           rating: BotEngine.startingRating(for: setup.category, history: history))
        planAtlasAnswer()
    }

    // Ticks once a second while the question is open.
    func run() async {
        await prepare()
        while result == nil && !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            guard phase == .choosing, let atlasPlan else { continue }
            timeLeft = max(timeLeft - 1, 0)
            let elapsed = Double(setup.timerSeconds - timeLeft)
            if !atlasAnswered && elapsed >= atlasPlan.seconds {
                atlasAnswers()
            }
            if timeLeft == 0 {
                phase = .timedOut
                selected = nil
                if !atlasAnswered { atlasAnswers() }
                engine.record(isCorrect: false, secondsTaken: Double(setup.timerSeconds))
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
        let secondsTaken = Double(setup.timerSeconds - timeLeft)
        let points = ScoringEngine.points(difficulty: level, isCorrect: isCorrect, secondsTaken: secondsTaken)
        playerScore += points
        if isCorrect { correctCount += 1 }
        // Score Atlas at the level the question was asked on, before it changes.
        if !atlasAnswered { atlasAnswers() }
        engine.record(isCorrect: isCorrect, secondsTaken: secondsTaken)
        phase = .locked(choice: choice, points: points)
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
        pickNextQuestion()
    }

    // MARK: Atlas

    // The next question is chosen to match the new level.
    private func pickNextQuestion() {
        let asked = Set(questions.map(\.id))
        if let next = BotEngine.nextQuestion(from: pool, level: level, asked: asked) {
            questions.append(next)
        }
        planAtlasAnswer()
    }

    private func planAtlasAnswer() {
        atlasAnswered = false
        mood = .thinking
        guard let question else { return }
        atlasPlan = engine.plan(for: question, timerSeconds: setup.timerSeconds, using: &generator)
    }

    private func atlasAnswers() {
        guard let atlasPlan else { return }
        atlasAnswered = true
        atlasScore += ScoringEngine.points(difficulty: level, isCorrect: atlasPlan.isCorrect,
                                           secondsTaken: atlasPlan.seconds)
        mood = atlasPlan.isCorrect ? .happy : .defeated
    }

    // Practice XP never changes the multiplayer rank.
    private func finish() async {
        let finished = BotMatchResult(playerScore: playerScore, atlasScore: atlasScore,
                                      correct: correctCount, total: questions.count,
                                      xpEarned: XPEngine.practice(correct: correctCount),
                                      finalDifficulty: level,
                                      insight: insight())
        await service.saveBotMatch(finished, category: setup.category)
        mood = finished.playerWon ? .defeated : .happy
        result = finished
    }

    // What Atlas learned, shown on the results screen.
    private func insight() -> String {
        let rating = Int(engine.playerRating.rounded())
        var text = "Atlas now rates you \(rating) in \(categoryName(setup.category)) and finished on \(level.title)."
        if let weakest = BotEngine.weakestCategory(in: history), weakest != setup.category {
            text += " Your weakest category so far is \(categoryName(weakest)), so practise that next."
        }
        return text
    }

    private func categoryName(_ token: CategoryToken) -> String {
        SeedData.categories.first { $0.token == token }?.name ?? token.rawValue.capitalized
    }
}
