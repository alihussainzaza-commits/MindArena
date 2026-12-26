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

    enum SaveState { case saving, saved, failed }
    private(set) var saveState: SaveState = .saving
    // The questions with the player's own answers, for the review screen.
    private(set) var review: [AnswerReviewItem] = []
    private(set) var isLoading = true

    // Atlas's plan for the current question.
    private(set) var atlasPlan: BotEngine.Plan?
    private var generator = SystemRandomNumberGenerator()
    // The player's history, used to set the starting rating and find weak categories.
    private var history: [HistoryEntry] = []
    private var isPrepared = false
    private var pool: [LiveQuestion] = []
    private var quickCorrect = 0
    private let loadQuestions: (CategoryToken) async -> [LiveQuestion]

    private let service: ProgressServiceProtocol

    init(setup: BotSetup, service: ProgressServiceProtocol? = nil,
         loadQuestions: ((CategoryToken) async -> [LiveQuestion])? = nil) {
        self.setup = setup
        self.loadQuestions = loadQuestions ?? { await BotQuestions.load(for: $0) }
        self.timeLeft = setup.timerSeconds
        self.engine = BotEngine(start: setup.start.startingDifficulty)
        self.service = service ?? FirestoreProgressService()
    }

    var totalQuestions: Int { min(setup.questionCount, pool.count) }
    var question: LiveQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    var isLastQuestion: Bool { index >= totalQuestions - 1 }
    var level: Difficulty { engine.level }
    var adaptive: AdaptiveDifficulty { engine.adaptive }

    // Reads the history once so Atlas starts at the player's real level for this category.
    // Also called by "Try again" when no questions came back.
    func prepare() async {
        guard !isPrepared else { return }
        isPrepared = true
        isLoading = true
        pool = await loadQuestions(setup.category)
        history = (try? await service.history()) ?? []
        isLoading = false
        guard !pool.isEmpty else {
            isPrepared = false
            return
        }
        engine = BotEngine(start: setup.start.startingDifficulty,
                           rating: BotEngine.startingRating(for: setup.category, history: history))
        pickNextQuestion()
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
                addToReview(choice: nil)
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
        if isCorrect {
            correctCount += 1
            if secondsTaken < ScoringEngine.quickAnswerSeconds { quickCorrect += 1 }
        }
        addToReview(choice: choice)
        // Score Atlas at the level the question was asked on, before it changes.
        if !atlasAnswered { atlasAnswers() }
        engine.record(isCorrect: isCorrect, secondsTaken: secondsTaken)
        phase = .locked(choice: choice, points: points)
    }

    private func addToReview(choice: Int?) {
        guard let question else { return }
        review.append(AnswerReviewItem(id: question.id, number: index + 1, question: question.text,
                                       options: question.options, correctIndex: question.correctIndex,
                                       chosenIndex: choice, explanation: question.explanation))
    }

    func nextQuestion() async {
        // Tapping the last button again must not finish the match twice.
        guard phase != .choosing, result == nil else { return }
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
                                      quickCorrect: quickCorrect,
                                      insight: insight())
        mood = finished.playerWon ? .defeated : .happy
        result = finished
        await save()
    }

    // Also used by "Try again". The match keeps its id, so it's only saved once.
    func save() async {
        guard let result, saveState != .saved else { return }
        saveState = .saving
        saveState = await service.saveBotMatch(result, category: setup.category) ? .saved : .failed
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

// Questions for a bot match, from the published quizzes of the chosen category.
enum BotQuestions {
    static func load(for category: CategoryToken) async -> [LiveQuestion] {
        let rooms = FirestoreRoomService()
        // Previews have no quizzes in Firestore, so they use the samples.
        guard rooms.syncsLive else { return SeedData.liveQuestions }
        var questions: [LiveQuestion] = []
        for quiz in await FirestoreQuizService().publishedQuizzes(in: category).shuffled() {
            // The room service already reads a quiz's questions, so describe the quiz as a room.
            var room = GameRoom(id: "bot-\(quiz.id)", code: "", name: quiz.title, hostName: "Atlas",
                                quizTitle: quiz.title, category: category, questionCount: quiz.questionCount,
                                timerSeconds: quiz.timePerQuestion, maxPlayers: 2)
            room.quizId = quiz.id
            questions = unique(questions + (await rooms.questions(for: room)))
            // Enough to pick from without reading every quiz.
            if questions.count >= 30 { break }
        }
        return questions.shuffled()
    }

    // Two quizzes can have the same question with different ids.
    static func unique(_ questions: [LiveQuestion]) -> [LiveQuestion] {
        var seen: Set<String> = []
        return questions.filter { seen.insert($0.text.lowercased()).inserted }
    }
}
