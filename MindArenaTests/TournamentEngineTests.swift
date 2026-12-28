//
//  TournamentEngineTests.swift
//  MindArenaTests
//
//  Created by Ali Hussain on 28/12/2026.
//

import Foundation
import Testing
@testable import MindArena

// Times are seconds after the tournament starts.
private let start = Date(timeIntervalSince1970: 1_000_000)
private func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }
private let schedule = TournamentSchedule(questions: 4, timerSeconds: 20)

private func play(_ uid: String, vs opponent: String, round: Int = 1, points: Int = 0, joined: Double = 0,
                  finished: Double? = nil, left: Double? = nil, results: [Bool] = [], seconds: [Double] = [],
                  tournament: String = "t") -> TournamentPlay {
    TournamentPlay(tournamentId: tournament, round: round, uid: uid, opponentId: opponent, questionCount: 4,
                   timerSeconds: 20, joinedAt: at(joined), results: results, seconds: seconds, points: points,
                   finishedAt: finished.map(at), leftAt: left.map(at))
}

struct TournamentEngineTests {
    // With 4 players round 1 is a-d and b-c.
    private let four = ["a", "b", "c", "d"].map { TournamentRegistration(id: $0, name: $0.uppercased()) }

    private func state(_ plays: [TournamentPlay], players: [TournamentRegistration]? = nil, now: Double) -> TournamentState {
        TournamentEngine.state(startAt: start, registrations: players ?? four, plays: plays,
                               schedule: schedule, now: at(now))
    }

    @Test func startsByItselfAtTheChosenTime() {
        #expect(state([], now: -1).phase == .upcoming)
        #expect(state([], now: 0).phase == .playing(round: 1))
        #expect(state([], now: 0).currentMatch(of: "a")?.id == "r1-1")
    }

    @Test func onePlayerIsNotEnough() {
        #expect(state([], players: [four[0]], now: 1).phase == .notEnoughPlayers)
    }

    @Test func absentPlayerLosesAfterAMinute() throws {
        let plays = [play("a", vs: "d"), play("b", vs: "c"), play("c", vs: "b")]
        #expect(state(plays, now: 59).currentMatch(of: "a") != nil)
        let later = state(plays, now: 70)
        #expect(later.currentMatch(of: "a") == nil)
        #expect(later.matches.first { $0.id == "r1-1" }?.winnerId == "a")
        #expect(later.isOut("d"))
    }

    @Test func joiningLateIsTheSameAsAbsent() {
        let plays = [play("a", vs: "d"), play("d", vs: "a", joined: 75)]
        #expect(state(plays, now: 80).matches.first { $0.id == "r1-1" }?.winnerId == "a")
    }

    @Test func nextRoundStartsAfterTheLastMatch() {
        let plays = [play("a", vs: "d", points: 900, finished: 30), play("d", vs: "a", points: 400, finished: 40),
                     play("b", vs: "c", points: 100, finished: 90), play("c", vs: "b", points: 500, finished: 50)]
        // a is through but the other match is still going.
        let waiting = state(plays.filter { $0.uid != "b" } + [play("b", vs: "c")], now: 60)
        #expect(waiting.phase == .playing(round: 1))
        #expect(waiting.currentMatch(of: "a") == nil)
        #expect(waiting.matches.first { $0.round == 2 }?.playerAId == "a")

        #expect(state(plays, now: 95).phase == .rest(nextRound: 2))
        #expect(state(plays, now: 95).roundStart == at(105))
        let final = state(plays, now: 105)
        #expect(final.phase == .playing(round: 2))
        #expect(final.currentMatch(of: "c")?.id == "r2-1")
    }

    @Test func roundEndsWhenTheTimeIsUp() {
        let plays = [play("a", vs: "d", points: 200, finished: 30), play("d", vs: "a", points: 600),
                     play("b", vs: "c", points: 100, finished: 90), play("c", vs: "b", points: 500, finished: 50)]
        #expect(state(plays, now: schedule.roundLength - 1).phase == .playing(round: 1))
        let after = state(plays, now: schedule.roundLength)
        #expect(after.phase == .rest(nextRound: 2))
        #expect(after.matches.first { $0.id == "r1-1" }?.winnerId == "d")
    }

    @Test func givingUpLosesEvenWithMorePoints() {
        let plays = [play("a", vs: "d", points: 900, left: 20), play("d", vs: "a")]
        #expect(state(plays, now: 21).matches.first { $0.id == "r1-1" }?.winnerId == "d")
    }

    @Test func removedPlayerLosesTheMatch() {
        var players = four
        players[3].removedAt = at(20)
        let plays = [play("a", vs: "d"), play("d", vs: "a", points: 900)]
        #expect(state(plays, players: players, now: 19).currentMatch(of: "d") != nil)
        #expect(state(plays, players: players, now: 21).matches.first { $0.id == "r1-1" }?.winnerId == "a")
    }

    @Test func removedBeforeTheStartHasNoPlace() {
        var players = four
        players[3].removedAt = at(-100)
        #expect(!state([], players: players, now: 0).matches.contains { $0.playerAId == "d" || $0.playerBId == "d" })
    }

    @Test func nobodyComes() {
        let end = state([], now: 10_000)
        #expect(end.phase == .finished)
        #expect(BracketBuilder.champion(end.matches) == nil)
    }

    @Test func finalCrownsTheChampion() {
        let plays = [play("a", vs: "b", points: 900, finished: 30), play("b", vs: "a", points: 400, finished: 40)]
        let end = state(plays, players: Array(four.prefix(2)), now: 41)
        #expect(end.phase == .finished)
        #expect(BracketBuilder.champion(end.matches) == "A")
    }

    // Phones look at different moments, but must agree on what already happened.
    @Test func resultsDoNotChangeLater() {
        let plays = [play("a", vs: "d", points: 900, finished: 30), play("d", vs: "a", points: 400, finished: 40),
                     play("b", vs: "c", points: 100, finished: 90), play("c", vs: "b", points: 500, finished: 50),
                     play("a", vs: "c", round: 2, joined: 106, left: 120), play("c", vs: "a", round: 2, joined: 107)]
        let early = state(plays, now: 121)
        let late = state(plays, now: 90_000)
        #expect(early.matches == late.matches)
        #expect(BracketBuilder.champion(late.matches) == "C")
    }
}

struct FairPlayTests {
    // One match where a wins and b does what the test says.
    private func match(_ number: Int, results: [Bool], seconds: [Double], joined: Double = 0, left: Double? = nil) -> [TournamentPlay] {
        [play("a", vs: "b", points: 1800, joined: joined, results: [true, true, true, true], seconds: [5, 5, 5, 5], tournament: "t\(number)"),
         play("b", vs: "a", points: results.filter { $0 }.count * 400, joined: joined, left: left, results: results, seconds: seconds, tournament: "t\(number)")]
    }

    @Test func normalLossIsFine() {
        let games = (1...5).flatMap { match($0, results: [true, false, true, false], seconds: [8, 12, 9, 15]) }
        #expect(!FairPlay.isBoosting(games, now: at(100)))
    }

    @Test func weakButHonestPlayerIsFine() {
        #expect(!FairPlay.wasGivenAway(match(1, results: [false, false, false, false], seconds: [9, 14, 8, 12])))
    }

    @Test func givingAwayIsNoticed() {
        #expect(FairPlay.wasGivenAway(match(1, results: [false, false, false, false], seconds: [1, 1, 1, 1])))
        #expect(FairPlay.wasGivenAway(match(1, results: [false, false, false, false], seconds: [20, 20, 20, 20])))
        #expect(FairPlay.wasGivenAway(match(1, results: [true], seconds: [5], left: 10)))
        // The other player never came.
        #expect(FairPlay.wasGivenAway([match(1, results: [], seconds: [])[0]]))
    }

    @Test func threeTimesInADayBlocksTheXP() {
        func games(_ count: Int) -> [TournamentPlay] {
            (1...count).flatMap { match($0, results: [true], seconds: [5], joined: Double($0) * 600, left: Double($0) * 600 + 10) }
        }
        #expect(!FairPlay.isBoosting(games(2), now: at(2000)))
        #expect(FairPlay.isBoosting(games(3), now: at(2000)))
        // A day later they start again.
        #expect(!FairPlay.isBoosting(games(3), now: at(2000 + 24 * 3600)))
    }

    @Test func pairKeyIsTheSameForBoth() {
        #expect(play("a", vs: "b").pairKey == play("b", vs: "a").pairKey)
    }
}

// Remembers what was saved.
@MainActor
private final class Log {
    var joined: [TournamentPlay] = []
    var saved: [TournamentPlay] = []
}

private struct FakeTournamentService: TournamentServiceProtocol {
    let snapshot: TournamentSnapshot
    let log: Log
    private let mock = MockTournamentService()

    func tournaments() async -> [Tournament] { [] }
    func registrations(for tournament: Tournament) async -> [TournamentRegistration] { [] }
    func submissions(for tournament: Tournament) async -> [QuizSubmission] { [] }
    func register(for tournament: Tournament) async throws -> Tournament { tournament }
    func withdraw(from tournament: Tournament) async throws -> Tournament { tournament }
    func refresh(_ tournament: Tournament) async -> Tournament { tournament }
    func publish(_ settings: TournamentSettings, hostName: String) async throws -> Tournament {
        try await mock.publish(settings, hostName: hostName)
    }
    func hostedTournaments() async -> [Tournament] { [] }
    func update(_ tournament: Tournament, with settings: TournamentSettings) async throws -> Tournament { tournament }
    func cancel(_ tournament: Tournament, reason: CancelReason) async {}
    func remove(_ playerID: String, from tournament: Tournament) async throws {}
    func watch(_ tournament: Tournament) -> AsyncStream<TournamentSnapshot> {
        AsyncStream { $0.yield(snapshot); $0.finish() }
    }
    func questions(for tournament: Tournament, round: Int) async -> [LiveQuestion] {
        (1...2).map { LiveQuestion(id: "\($0)", text: "Q\($0)", options: ["a", "b", "c", "d"], correctIndex: 1, explanation: "") }
    }
    func join(_ play: TournamentPlay) async throws { await MainActor.run { log.joined.append(play) } }
    func save(_ play: TournamentPlay) async throws { await MainActor.run { log.saved.append(play) } }
    func collectRewards(_ snapshot: TournamentSnapshot, state: TournamentState) async -> TournamentRewards { .init() }
    func close(_ tournament: Tournament, state: TournamentState) async {}
}

@MainActor
struct TournamentLiveModelTests {
    private let log = Log()

    private func model(uid: String = "a", isPlayer: Bool = true) async -> TournamentLiveModel {
        var event = SeedData.tournaments[0]
        event.startAt = ServerClock.now.addingTimeInterval(-1)
        event.questionsPerRound = 2
        let players = ["a", "b"].map { TournamentRegistration(id: $0, name: $0) }
        let service = FakeTournamentService(snapshot: TournamentSnapshot(tournament: event, registrations: players), log: log)
        let model = TournamentLiveModel(tournament: event, uid: uid, isPlayer: isPlayer, service: service)
        await model.listen()
        for _ in 0..<50 {
            model.step()
            try? await Task.sleep(for: .milliseconds(10))
        }
        return model
    }

    @Test func matchOpensWithoutATap() async {
        let model = await model()
        #expect(log.joined.count == 1)
        #expect(log.joined.first?.opponentId == "b")
        #expect(model.isAnswering)
        #expect(model.question?.text == "Q1")
    }

    @Test func nextQuestionComesByItself() async {
        let model = await model()
        model.select(1)
        model.submit()
        #expect(model.play?.results == [true])
        model.step(at: ServerClock.now.addingTimeInterval(4))
        #expect(model.index == 1)
        #expect(model.phase == .choosing)
    }

    @Test func waitingAfterTheLastQuestion() async {
        let model = await model()
        model.select(1)
        model.submit()
        model.step(at: ServerClock.now.addingTimeInterval(4))
        model.select(0)
        model.submit()
        #expect(model.play?.finishedAt != nil)
        #expect(model.play?.results == [true, false])
        model.step(at: ServerClock.now.addingTimeInterval(8))
        #expect(!model.isAnswering)
        #expect(model.myMatch != nil)
    }

    @Test func timeSpentInAnotherAppCountsAsMissed() async {
        let model = await model()
        model.step(at: ServerClock.now.addingTimeInterval(50))
        #expect(model.play?.results == [false, false])
        #expect(model.phase == .timedOut)
    }

    @Test func hostOnlyWatches() async {
        let model = await model(uid: "a", isPlayer: false)
        #expect(log.joined.isEmpty)
        #expect(!model.isAnswering)
    }
}
