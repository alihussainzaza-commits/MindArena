//
//  QuizCreatorTests.swift
//  MindArenaTests
//
//  Created by Hamza Rasheed on 23/12/2026.
//

import Foundation
import Testing
@testable import MindArena

// Quizzes kept in memory, and saving can be made to fail.
@MainActor
private final class FakeQuizService: QuizServiceProtocol {
    var library: [CreatorQuiz] = []
    var failSaving = false
    private(set) var saves = 0

    func quizzes() async -> [CreatorQuiz] { library }

    func save(_ quiz: CreatorQuiz) async throws {
        if failSaving { throw QuizError.notSignedIn }
        saves += 1
        library.removeAll { $0.id == quiz.id }
        library.append(quiz)
    }

    func submit(_ quiz: CreatorQuiz) async throws -> CreatorQuiz {
        var sent = quiz
        sent.status = .inReview
        try await save(sent)
        return sent
    }

    func delete(_ id: String) async {}
    func generate(_ request: AIRequest) async throws -> [QuizQuestion] { [] }
    func leaderboard(scope: LeaderboardScope, category: CategoryToken?) async -> [LeaderboardEntry] { [] }
    func myRanking(scope: LeaderboardScope, category: CategoryToken?) async -> MyRanking {
        MyRanking(rank: 1, xp: 0, placesGained: 0, xpToNext: 0)
    }
}

@MainActor
struct QuizCreatorTests {
    private let service = FakeQuizService()

    private func question(_ text: String) -> QuizQuestion {
        QuizQuestion(id: UUID().uuidString, text: text, options: ["1", "2", "3", "4"], explanation: "Because")
    }

    @Test func editorKnowsWhenSomethingChanged() async {
        let model = QuizEditorViewModel(quizID: "new", isNew: true, service: service)
        await model.load()
        // An empty new quiz isn't worth saving.
        #expect(!model.hasChanges)
        model.quiz?.title = "Number patterns"
        #expect(model.hasChanges)
        await model.saveDraft()
        #expect(!model.hasChanges)
        model.updateQuestion { $0.text = "What comes next?" }
        #expect(model.hasChanges)
    }

    @Test func longDescriptionGivesAShortTitle() {
        #expect(AIRequest(topic: "Number patterns").suggestedTitle == "Number patterns")
        #expect(AIRequest(topic: " Planets. Mostly about their size ").suggestedTitle == "Planets")
        let long = AIRequest(topic: "Questions about the history of computers from the first machines until today")
        #expect(long.suggestedTitle == "Questions about the history of computers")
        #expect(AIRequest(topic: String(repeating: "a", count: 90)).suggestedTitle.count == 40)
    }

    @Test func newQuizIsNotSavedUntilTheCreatorSaves() async {
        let model = QuizEditorViewModel(quizID: "new", isNew: true, service: service)
        await model.load()
        #expect(model.quiz != nil)
        #expect(await model.saveBeforeAI())
        #expect(service.saves == 0)
        model.quiz?.title = "Number patterns"
        await model.saveDraft()
        #expect(service.saves == 1)
    }

    @Test func failedSaveDoesNotSayDraftSaved() async {
        service.library = [CreatorQuiz.blank(id: "q1")]
        let model = QuizEditorViewModel(quizID: "q1", service: service)
        await model.load()
        service.failSaving = true
        let saved = await model.saveDraft()
        #expect(!saved)
        #expect(!model.isSaved)
        #expect(model.errorMessage != nil)
    }

    @Test func questionsAddedByTheAIStudioAreKept() async {
        service.library = [CreatorQuiz.blank(id: "q1", title: "Patterns")]
        let model = QuizEditorViewModel(quizID: "q1", service: service)
        await model.load()
        // The AI studio saves straight to the quiz while the editor is underneath.
        var fromAI = service.library[0]
        fromAI.questions = [question("2, 4, 8, ?"), question("1, 3, 5, ?")]
        try? await service.save(fromAI)
        await model.reload()
        await model.saveDraft()
        #expect(service.library.first?.questions.count == 2)
    }

    @Test func publishedQuizGetsANewVersionAsADraft() async {
        var published = CreatorQuiz.blank(id: "live", title: "Patterns")
        published.questions = [question("2, 4, 8, ?")]
        published.status = .published
        service.library = [published]
        let model = QuizEditorViewModel(quizID: "live", service: service)
        await model.load()
        #expect(model.isLocked)
        let id = await model.newVersion()
        let copy = service.library.first { $0.id == id }
        #expect(copy?.status == .draft)
        #expect(copy?.revisionOf == "live")
        #expect(copy?.questions.first?.text == "2, 4, 8, ?")
        #expect(copy?.questions.first?.id != published.questions.first?.id)
        // Asking again opens the same draft instead of making another one.
        #expect(await model.newVersion() == id)
    }

    @Test func weeklyXPStartsAgainInANewWeek() {
        #expect(GameRecorder.weeklyXP(saved: 300, savedWeek: "2026-W52", adding: 50, week: "2026-W52") == 350)
        #expect(GameRecorder.weeklyXP(saved: 300, savedWeek: "2026-W51", adding: 50, week: "2026-W52") == 50)
        #expect(GameRecorder.weeklyXP(saved: 300, savedWeek: nil, adding: 50, week: "2026-W52") == 50)
    }

    @Test func weekRangeIsMondayToSunday() throws {
        let wednesday = try #require(Calendar(identifier: .gregorian)
            .date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 12)))
        // Monday the 21st to Sunday the 27th. Month names depend on the language, so only the days are checked.
        let range = wednesday.weekRangeText
        #expect(range.contains("21") && range.contains("27"))
        #expect(wednesday.weekID == "2026-W52")
    }
}
