//
//  QuizPracticeViewModel.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 24/12/2026.
//

import SwiftUI

// Runs a solo quiz: loads the questions, counts down and keeps the score.
@MainActor
@Observable
final class QuizPracticeViewModel {
    let quiz: QuizSummary
    let difficulty: Difficulty
    // Seconds for each question, 0 means no timer.
    let secondsPerQuestion: Int

    private(set) var questions: [LiveQuestion] = []
    private(set) var isLoading = true
    private(set) var index = 0
    private(set) var timeLeft: Int
    private(set) var phase: AnswerPhase = .choosing
    private(set) var selected: Int?
    private(set) var score = 0
    private(set) var correctCount = 0
    private(set) var isSaving = false
    private(set) var result: QuizPracticeResult?

    private var quickCorrect = 0
    private var gameID = UUID().uuidString
    private let service: QuizPracticeServiceProtocol

    init(quiz: QuizSummary, difficulty: Difficulty, service: QuizPracticeServiceProtocol? = nil) {
        self.quiz = quiz
        self.difficulty = difficulty
        self.service = service ?? FirestoreQuizPracticeService()
        secondsPerQuestion = Self.seconds(for: difficulty, quizTime: quiz.timePerQuestion)
        timeLeft = secondsPerQuestion
    }

    // Medium uses the quiz's own time, Easy gives half again and Hard only half.
    static func seconds(for difficulty: Difficulty, quizTime: Int) -> Int {
        guard quizTime > 0 else { return 0 }
        return switch difficulty {
        case .easy: quizTime * 3 / 2
        case .medium: quizTime
        case .hard: max(5, quizTime / 2)
        }
    }

    var hasTimer: Bool { secondsPerQuestion > 0 }
    var question: LiveQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    var isLastQuestion: Bool { index >= questions.count - 1 }
    var progress: Double { questions.isEmpty ? 0 : Double(index) / Double(questions.count) }

    func load() async {
        isLoading = true
        questions = await service.questions(for: quiz, level: difficulty).map { question in
            // Points follow the difficulty the player picked.
            var question = question
            question.difficulty = difficulty
            return question
        }
        isLoading = false
    }

    // Counts down while the screen is open.
    func run() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            tick()
        }
    }

    func tick() {
        guard hasTimer, phase == .choosing, question != nil, result == nil else { return }
        timeLeft -= 1
        if timeLeft <= 0 {
            timeLeft = 0
            selected = nil
            phase = .timedOut
        }
    }

    func select(_ choice: Int) {
        guard phase == .choosing else { return }
        selected = choice
    }

    // First tap picks an answer, a second tap on the same one sends it.
    // A different answer only moves the pick.
    func tap(_ choice: Int) {
        if selected == choice { submit() } else { select(choice) }
    }

    func submit() {
        guard phase == .choosing, let selected, let question else { return }
        let isCorrect = selected == question.correctIndex
        // Without a timer there is no speed bonus.
        let taken = hasTimer ? Double(secondsPerQuestion - timeLeft) : ScoringEngine.quickAnswerSeconds
        let points = ScoringEngine.points(difficulty: difficulty, isCorrect: isCorrect, secondsTaken: taken)
        score += points
        if isCorrect {
            correctCount += 1
            if taken < ScoringEngine.quickAnswerSeconds { quickCorrect += 1 }
        }
        phase = .locked(choice: selected, points: points)
    }

    func next() async {
        guard phase != .choosing, !isSaving, result == nil else { return }
        guard isLastQuestion else {
            index += 1
            startQuestion()
            return
        }
        let finished = QuizPracticeResult(id: gameID, quiz: quiz, difficulty: difficulty, points: score,
                                          correct: correctCount, total: questions.count,
                                          quickCorrect: quickCorrect)
        isSaving = true
        await service.save(finished)
        isSaving = false
        result = finished
    }

    func restart() {
        // A random mix gets new questions, a quiz stays the same.
        if quiz.isRandomMix {
            questions = []
            Task { await load() }
        }
        gameID = UUID().uuidString
        index = 0
        score = 0
        correctCount = 0
        quickCorrect = 0
        result = nil
        startQuestion()
    }

    private func startQuestion() {
        selected = nil
        timeLeft = secondsPerQuestion
        phase = .choosing
    }
}
