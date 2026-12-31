//
//  DemoPlayersTests.swift
//  MindArenaTests
//

import Foundation
import Testing
@testable import MindArena

@MainActor
struct DemoPlayersTests {
    private let start = Date(timeIntervalSince1970: 1_000_000)
    private let questions = (0..<5).map {
        LiveQuestion(id: "\($0)", text: "Question", options: ["a", "b", "c", "d"], correctIndex: 1, explanation: "")
    }

    // Plays a whole tournament second by second, the way the phones do.
    // Real players answer everything right, 5 seconds each.
    private func run(demo: Int, real: Int, settings: DemoSettings,
                     patience: TimeInterval = 0) async -> (state: TournamentState, snapshot: TournamentSnapshot, seconds: Int) {
        var event = Tournament(id: "cup", name: "Cup", hostName: "Maya", quizTitle: "Mix", category: .reasoning,
                               maxPlayers: demo + real, registeredCount: demo + real, startAt: start)
        event.questionsPerRound = questions.count
        event.timerSeconds = 20
        let people = (0..<real).map { TournamentRegistration(id: "real\($0)", name: "Real \($0)") }
        let made = DemoPlayers.names.prefix(demo).map { TournamentRegistration(id: DemoPlayers.id(for: $0), name: $0) }
        var snapshot = TournamentSnapshot(tournament: event, registrations: people + made)
        var state = snapshot.state(at: start)

        for second in 0..<7200 {
            // Lets the other tests have a turn, some of them measure time.
            await Task.yield()
            let now = start.addingTimeInterval(Double(second))
            state = snapshot.state(at: now)
            if state.phase == .finished { return (state, snapshot, second) }
            var changed = DemoPlayers.moves(in: snapshot, state: state, questions: questions, settings: settings,
                                            now: now, patience: patience).map(\.play)
            for person in people {
                guard let match = state.currentMatch(of: person.id) else { continue }
                var play = snapshot.play(of: person.id, round: match.round) ?? TournamentPlay(
                    tournamentId: event.id, round: match.round, uid: person.id,
                    opponentId: (match.playerAId == person.id ? match.playerBId : match.playerAId) ?? "",
                    questionCount: questions.count, timerSeconds: 20, joinedAt: now)
                if play.finishedAt == nil, now.timeIntervalSince(play.joinedAt) >= Double(play.results.count + 1) * 8 {
                    play.results.append(true)
                    play.seconds.append(5)
                    play.points += 450
                    if play.results.count == questions.count { play.finishedAt = now }
                }
                changed.append(play)
            }
            for play in changed {
                snapshot.plays.removeAll { $0.id == play.id }
                snapshot.plays.append(play)
            }
        }
        return (state, snapshot, 7200)
    }

    @Test func thereAreEnoughDifferentNames() {
        #expect(Set(DemoPlayers.names).count == DemoPlayers.names.count)
        #expect(DemoPlayers.names.count >= (RoomSettings.playerLimits.last ?? 0))
        let first = DemoPlayers.newNames(60, taken: [])
        let second = DemoPlayers.newNames(60, taken: Set(first.map { DemoPlayers.id(for: $0) }))
        #expect(first.count == 60 && second.count == 60)
        #expect(Set(first).isDisjoint(with: second))
    }

    @Test func onlyDemoIdsAreDemoPlayers() {
        #expect(DemoPlayers.isDemo("demo-sam-patel"))
        #expect(!DemoPlayers.isDemo("k3JhQ9"))
        #expect(!DemoPlayers.isDemo(nil))
    }

    // Two phones must work out the same answer.
    @Test func answersAreTheSameEveryTime() {
        let answers = (0..<2).map { _ in
            (0..<20).map { index in
                DemoPlayers.answer(player: "demo-a", game: "g", index: index, difficulty: .medium, timerSeconds: 20,
                                   facesRealPlayer: false, settings: DemoSettings())
            }
        }
        #expect(answers[0] == answers[1])
        #expect(Set(answers[0].map(\.seconds)).count > 10)
    }

    @Test(arguments: [0, 10, 20, 60], [true, false])
    func answersComeBeforeTheTimeIsUp(timer: Int, fast: Bool) {
        for index in 0..<200 {
            let answer = DemoPlayers.answer(player: "demo-\(index)", game: "g", index: index, difficulty: .hard,
                                            timerSeconds: timer, facesRealPlayer: true, settings: DemoSettings(fastAnswers: fast))
            #expect(answer.seconds >= 3)
            #expect(answer.seconds < Double(timer > 0 ? timer : 16))
        }
    }

    @Test(arguments: [2, 7, 32])
    func tournamentOfDemoPlayersEndsWithAChampion(count: Int) async {
        let result = await run(demo: count, real: 0, settings: DemoSettings(isOn: true))
        #expect(result.state.phase == .finished)
        #expect(BracketBuilder.champion(result.state.matches) != nil)
        // Everyone turned up and answered everything.
        #expect(result.snapshot.plays.allSatisfy { $0.results.count == questions.count && $0.finishedAt != nil })
        #expect(result.snapshot.plays.count == (count - 1) * 2)
    }

    @Test func realPlayerCanWinAgainstThirtyOne() async {
        let result = await run(demo: 31, real: 1, settings: DemoSettings(isOn: true))
        #expect(result.state.phase == .finished)
        #expect(BracketBuilder.champion(result.state.matches) == "Real 0")
    }

    @Test func fastAnswersMakeItShorter() async {
        let normal = await run(demo: 16, real: 0, settings: DemoSettings(isOn: true)).seconds
        let fast = await run(demo: 16, real: 0, settings: DemoSettings(isOn: true, fastAnswers: true)).seconds
        #expect(fast < normal)
    }

    // The app does this every second, so it has to be quick for the biggest tournament too.
    @Test func oneStepIsQuick() {
        var event = Tournament(id: "cup", name: "Cup", hostName: "Maya", quizTitle: "Mix", category: .reasoning,
                               maxPlayers: 64, registeredCount: 64, startAt: start)
        event.questionsPerRound = questions.count
        var snapshot = TournamentSnapshot(tournament: event, registrations: DemoPlayers.names.prefix(64).map {
            TournamentRegistration(id: DemoPlayers.id(for: $0), name: $0)
        })
        let time = ContinuousClock().measure {
            let now = start.addingTimeInterval(10)
            let moves = DemoPlayers.moves(in: snapshot, state: snapshot.state(at: now), questions: questions,
                                          settings: DemoSettings(isOn: true), now: now)
            snapshot.plays = moves.map(\.play)
        }
        #expect(snapshot.plays.count == 64)
        #expect(time < .milliseconds(100))
    }

    // If only a slower helper phone is there, nobody misses the first minute.
    @Test func helperPhonesAreInTime() async {
        let result = await run(demo: 8, real: 0, settings: DemoSettings(isOn: true), patience: 5)
        #expect(result.snapshot.plays.count == 14)
        #expect(result.state.phase == .finished)
    }

    // Beating a demo player must not look like a match that was given away.
    @Test func beatingDemoPlayersStillGivesXP() async {
        for settings in [DemoSettings(isOn: true), DemoSettings(isOn: true, fastAnswers: true)] {
            let plays = await run(demo: 31, real: 1, settings: settings).snapshot.plays
            for round in 1...5 {
                let mine = plays.first { $0.uid == "real0" && $0.round == round }
                let match = plays.filter { $0.round == round && ($0.uid == "real0" || $0.uid == mine?.opponentId) }
                #expect(match.count == 2)
                #expect(!FairPlay.wasGivenAway(match))
            }
        }
    }

    @Test func accountIsLeftOneXPShort() {
        #expect(DemoStudioService.xpBeforeNextLevel(totalXP: 0) == 99)
        #expect(DemoStudioService.xpBeforeNextLevel(totalXP: 150) == 299)
        #expect(DemoStudioService.xpBeforeNextLevel(totalXP: 9000) == nil)
    }

    @Test func demoModeIsOffWithoutSettings() {
        #expect(DemoDirector.decode([:]) == DemoSettings())
        #expect(!DemoDirector.decode([:]).isOn)
        #expect(DemoDirector.decode(["isOn": true, "fastAnswers": true]).fastAnswers)
    }
}
