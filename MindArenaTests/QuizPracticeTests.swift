//
//  QuizPracticeTests.swift
//  MindArenaTests
//
//  Created by Yousif Husain Kadhem on 24/12/2026.
//

import AVFoundation
import Testing
@testable import MindArena

@MainActor
private final class FakePracticeService: QuizPracticeServiceProtocol {
    private(set) var saved: [QuizPracticeResult] = []

    func questions(for quiz: QuizSummary, level: Difficulty) async -> [LiveQuestion] {
        (1...2).map {
            LiveQuestion(id: "\($0)", text: "Question \($0)", options: ["a", "b", "c", "d"],
                         correctIndex: 1, explanation: "")
        }
    }

    func timesPlayed(_ quiz: QuizSummary, before gameID: String) async -> Int { saved.count }
    func save(_ result: QuizPracticeResult) async { saved.append(result) }
}

@MainActor
struct QuizPracticeTests {
    private let service = FakePracticeService()

    private func start(_ difficulty: Difficulty = .medium) async -> QuizPracticeViewModel {
        let quiz = QuizSummary(id: "q", title: "Logic", category: .reasoning, difficulty: .medium,
                               questionCount: 2, timePerQuestion: 20, creatorName: "Nina", plays: 0)
        let model = QuizPracticeViewModel(quiz: quiz, difficulty: difficulty, service: service)
        await model.load()
        return model
    }

    @Test func difficultyChangesTheTimer() {
        #expect(QuizPracticeViewModel.seconds(for: .easy, quizTime: 20) == 30)
        #expect(QuizPracticeViewModel.seconds(for: .medium, quizTime: 20) == 20)
        #expect(QuizPracticeViewModel.seconds(for: .hard, quizTime: 20) == 10)
        #expect(QuizPracticeViewModel.seconds(for: .hard, quizTime: 0) == 0)
    }

    @Test func fullGameGivesPracticeXP() async {
        let model = await start()
        model.select(1)
        model.submit()
        #expect(model.score == 450)
        await model.next()
        model.select(0)
        model.submit()
        await model.next()

        #expect(model.result?.correct == 1)
        #expect(model.result?.xp == XPEngine.practice(correct: 1))
        #expect(service.saved.count == 1)
    }

    @Test func tappingTheLastButtonAgainSavesOnce() async {
        let model = await start()
        for _ in 0..<2 {
            model.select(1)
            model.submit()
            await model.next()
        }
        await model.next()
        await model.next()
        #expect(service.saved.count == 1)
    }

    @Test func runningOutOfTimeScoresNothing() async {
        let model = await start(.hard)
        model.select(1)
        for _ in 0..<10 { model.tick() }
        #expect(model.phase == .timedOut)
        model.submit()
        #expect(model.score == 0)
    }

    @Test func playingAgainIsANewGame() async {
        let model = await start()
        for _ in 0..<2 {
            for _ in 0..<2 {
                model.select(1)
                model.submit()
                await model.next()
            }
            model.restart()
        }
        #expect(Set(service.saved.map(\.id)).count == 2)
    }

    @Test func playingAgainGivesLessXP() async {
        let model = await start()
        for _ in 0..<5 {
            for _ in 0..<2 {
                model.select(1)
                model.submit()
                await model.next()
            }
            model.restart()
        }
        // 2 right answers is 30 XP, then 50%, 25% and 10%.
        #expect(service.saved.map(\.xp) == [30, 15, 8, 3, 3])
    }

    @Test(arguments: SoundEffect.allCases)
    func soundsCanBePlayed(_ effect: SoundEffect) throws {
        let player = try AVAudioPlayer(data: SoundPlayer.wav(for: effect.notes))
        #expect(player.duration > 0.1)
    }
}
