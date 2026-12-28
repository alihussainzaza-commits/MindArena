//
//  TournamentAndQuizCheckTests.swift
//  MindArenaTests
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import Foundation
import Testing
@testable import MindArena

// Testing for F4 (tournaments): plays whole events second by second,
// the way the phones do, with everyone reading the same saved answers.
@MainActor
struct WholeTournamentTests {
    private let start = Date(timeIntervalSince1970: 1_000_000)
    private let schedule = TournamentSchedule(questions: 5, timerSeconds: 20)

    private struct Event {
        var states: [TournamentState] = []
        var plays: [TournamentPlay] = []
        var end: TournamentState { states[states.count - 1] }
    }

    // absent: players who registered but never open the app.
    private func run(players count: Int, absent: Set<String> = []) -> Event {
        let players = (1...count).map { TournamentRegistration(id: "p\($0)", name: "Player \($0)") }
        var event = Event()
        for second in 0..<6000 {
            let now = start.addingTimeInterval(Double(second))
            let state = TournamentEngine.state(startAt: start, registrations: players, plays: event.plays,
                                               schedule: schedule, now: now)
            event.states.append(state)
            if state.phase == .finished { break }
            guard case .playing(let round) = state.phase else { continue }

            for (index, player) in players.enumerated() where !absent.contains(player.id) {
                guard let match = state.currentMatch(of: player.id) else { continue }
                if let mine = event.plays.firstIndex(where: { $0.uid == player.id && $0.round == round }) {
                    // Everyone needs a different time to finish.
                    let playedFor = now.timeIntervalSince(event.plays[mine].joinedAt)
                    if event.plays[mine].finishedAt == nil, playedFor >= Double(30 + index * 3) {
                        event.plays[mine].results = [true, true, false, true, false]
                        event.plays[mine].seconds = [5, 5, 5, 5, 5]
                        // The later the player registered, the better they play.
                        event.plays[mine].points = 500 + index * 100
                        event.plays[mine].finishedAt = now
                    }
                } else {
                    let opponent = match.playerAId == player.id ? match.playerBId : match.playerAId
                    event.plays.append(TournamentPlay(tournamentId: "t", round: round, uid: player.id,
                                                      opponentId: opponent ?? "", questionCount: 5,
                                                      timerSeconds: 20, joinedAt: now))
                }
            }
        }
        return event
    }

    @Test(arguments: 2...16)
    func bestPlayerWins(count: Int) {
        let event = run(players: count)
        #expect(event.end.phase == .finished)
        #expect(BracketBuilder.champion(event.end.matches) == "Player \(count)")
        #expect(!event.end.matches.contains { !$0.isDecided })
        // Everyone else lost exactly one match.
        for number in 1..<count {
            let lost = event.end.matches.filter {
                $0.isDecided && [$0.playerAId, $0.playerBId].contains("p\(number)") && $0.winnerId != "p\(number)"
            }
            #expect(lost.count == 1)
        }
    }

    @Test func roundsGoUpAndNeverBack() {
        let event = run(players: 8)
        var rounds: [Int] = []
        for state in event.states {
            if case .playing(let round) = state.phase, rounds.last != round { rounds.append(round) }
        }
        #expect(rounds == [1, 2, 3])
    }

    // There are always 15 seconds to rest between two rounds.
    @Test func restBetweenRounds() {
        let rests = run(players: 4).states.filter { $0.phase == .rest(nextRound: 2) }
        #expect((14...16).contains(rests.count))
    }

    @Test(arguments: [3, 5, 8, 11])
    func absentFavouriteIsOut(count: Int) {
        let event = run(players: count, absent: ["p\(count)"])
        #expect(event.end.phase == .finished)
        #expect(event.end.isOut("p\(count)"))
        #expect(BracketBuilder.champion(event.end.matches) == "Player \(count - 1)")
    }

    @Test func onlyOnePlayerComes() {
        let event = run(players: 6, absent: ["p1", "p2", "p3", "p5", "p6"])
        #expect(event.end.phase == .finished)
        #expect(BracketBuilder.champion(event.end.matches) == "Player 4")
    }
}

// Testing for F7 (custom quizzes and AI questions).
@MainActor
struct QuizCheckTests {
    private func question(options: [String] = ["1", "2", "3", "4"], explanation: String = "Because") -> QuizQuestion {
        QuizQuestion(id: "q", text: "How many?", options: options, explanation: explanation)
    }

    @Test func answersHaveToBeDifferent() {
        #expect(question().isComplete)
        #expect(!question(options: ["1", "2", "2 ", "4"]).isComplete)
        #expect(!question(options: ["1", "2", "3", " "]).isComplete)
        #expect(!question(explanation: " ").isComplete)
        // Empty answers are missing, not repeated.
        #expect(!question(options: ["1", "", "", ""]).hasRepeatedAnswer)
    }

    @Test func quizWithRepeatedAnswersCannotBeSubmitted() {
        var quiz = CreatorQuiz.blank(id: "quiz", title: "Test quiz")
        quiz.questions = [question()]
        #expect(quiz.canSubmit)
        quiz.questions.append(question(options: ["a", "a", "b", "c"]))
        #expect(!quiz.canSubmit)
    }

    @Test func brokenAIQuestionsAreDropped() throws {
        let json = """
        [{"text":"Good one?","options":["a","b","c","d"],"correctIndex":2,"explanation":"Yes"},
         {"text":"good one? ","options":["e","f","g","h"],"correctIndex":0,"explanation":"Repeated"},
         {"text":"Already there?","options":["a","b","c","d"],"correctIndex":0,"explanation":"In the quiz"},
         {"text":"Three options?","options":["a","b","c"],"correctIndex":0,"explanation":"No"},
         {"text":"Bad index?","options":["a","b","c","d"],"correctIndex":4,"explanation":"No"},
         {"text":"Same answers?","options":["a","a","c","d"],"correctIndex":0,"explanation":"No"},
         {"text":"No reason?","options":["a","b","c","d"],"correctIndex":0,"explanation":" "}]
        """
        let questions = try AIQuestionService.questions(from: Data(json.utf8), avoiding: ["ALREADY there?"])
        #expect(questions.map(\.text) == ["Good one?"])
        #expect(questions.first?.correctIndex == 2)
        #expect(questions.first?.isAIGenerated == true)
    }

    @Test func textThatIsNotJSONFails() {
        #expect(throws: (any Error).self) { try AIQuestionService.questions(from: Data("Sorry, I can't".utf8)) }
    }

    @Test func promptHasEverythingTheCreatorChose() {
        var request = AIRequest()
        request.topic = " Planets "
        request.count = 8
        request.difficulty = .hard
        let prompt = AIQuestionService.prompt(for: request, category: .general, avoiding: ["Which planet is red?"])
        #expect(prompt.contains("Write 8 "))
        #expect(prompt.contains("asked for: Planets"))
        #expect(prompt.contains("Hard"))
        #expect(prompt.contains("Which planet is red?"))
    }
}
