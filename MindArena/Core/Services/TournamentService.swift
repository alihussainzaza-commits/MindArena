//
//  TournamentService.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import Foundation

// Why an event couldn't be changed.
enum TournamentError: LocalizedError {
    case notFound, alreadyStarted, tooManyPlayers, removed

    var errorDescription: String? {
        switch self {
        case .notFound: "This tournament doesn't exist any more."
        case .alreadyStarted: "This tournament has already started."
        case .tooManyPlayers: "More players have registered than the new limit allows."
        case .removed: "The host removed you from this tournament."
        }
    }
}

// Everything the tournament screens need, for players and hosts.
protocol TournamentServiceProtocol: Sendable {
    func tournaments() async -> [Tournament]
    func registrations(for tournament: Tournament) async -> [TournamentRegistration]
    func submissions(for tournament: Tournament) async -> [QuizSubmission]
    func register(for tournament: Tournament) async throws -> Tournament
    func withdraw(from tournament: Tournament) async throws -> Tournament
    // The same event with its newest status and places.
    func refresh(_ tournament: Tournament) async -> Tournament
    func publish(_ settings: TournamentSettings, hostName: String) async throws -> Tournament

    // Host side
    func hostedTournaments() async -> [Tournament]
    func update(_ tournament: Tournament, with settings: TournamentSettings) async throws -> Tournament
    func cancel(_ tournament: Tournament, reason: CancelReason) async

    // Takes a player out. Their opponent goes through.
    func remove(_ playerID: String, from tournament: Tournament) async throws

    // Live tournament. The rounds run by themselves, so the screens only watch
    // it and each player saves their own answers.
    func watch(_ tournament: Tournament) -> AsyncStream<TournamentSnapshot>
    func questions(for tournament: Tournament, round: Int) async -> [LiveQuestion]
    func join(_ play: TournamentPlay) async throws
    func save(_ play: TournamentPlay) async throws
    // Saves the player's finished matches and the champion's prize.
    func collectRewards(_ snapshot: TournamentSnapshot, state: TournamentState) async -> TournamentRewards
    // Writes down that the event is over, so the lists don't have to work it out again.
    func close(_ tournament: Tournament, state: TournamentState) async
}

// What a player got from a tournament so far.
struct TournamentRewards: Equatable {
    // Only what was added now, 0 when it was saved before.
    var newXP = 0
    // Rounds without xp, because the two players kept giving each other wins.
    var blockedRounds: Set<Int> = []
}

// MARK: - Test version

struct MockTournamentService: TournamentServiceProtocol {
    func tournaments() async -> [Tournament] {
        try? await Task.sleep(for: .milliseconds(250))
        return SeedData.tournaments
    }

    func registrations(for tournament: Tournament) async -> [TournamentRegistration] {
        SeedData.sampleRegistrations
    }

    func submissions(for tournament: Tournament) async -> [QuizSubmission] {
        SeedData.sampleSubmissions
    }

    func register(for tournament: Tournament) async throws -> Tournament {
        try await Task.sleep(for: .milliseconds(300))
        var updated = tournament
        guard updated.registeredCount < updated.maxPlayers else { throw RoomJoinError.full }
        updated.isRegistered = true
        updated.registeredCount += 1
        return updated
    }

    func withdraw(from tournament: Tournament) async throws -> Tournament {
        try await Task.sleep(for: .milliseconds(300))
        var updated = tournament
        updated.isRegistered = false
        updated.registeredCount = max(updated.registeredCount - 1, 0)
        return updated
    }

    func refresh(_ tournament: Tournament) async -> Tournament { tournament }

    func publish(_ settings: TournamentSettings, hostName: String) async throws -> Tournament {
        try await Task.sleep(for: .milliseconds(300))
        guard let quiz = settings.quiz else { throw RoomJoinError.notFound }
        return Tournament(id: UUID().uuidString,
                          name: settings.name.trimmingCharacters(in: .whitespaces),
                          hostName: hostName, quizTitle: quiz.title, category: quiz.category,
                          maxPlayers: settings.playerLimit, registeredCount: 0,
                          timerSeconds: settings.timerSeconds, startAt: settings.startAt,
                          visibility: settings.visibility,
                          shuffleAnswers: settings.shuffleAnswers,
                          allowSpectators: settings.allowSpectators)
    }

    func hostedTournaments() async -> [Tournament] {
        await tournaments()
    }

    // Editing keeps the same event and its registrations.
    func update(_ tournament: Tournament, with settings: TournamentSettings) async throws -> Tournament {
        try await Task.sleep(for: .milliseconds(300))
        var updated = tournament
        updated.apply(settings)
        return updated
    }

    func cancel(_ tournament: Tournament, reason: CancelReason) async {}

    func remove(_ playerID: String, from tournament: Tournament) async throws {}

    func watch(_ tournament: Tournament) -> AsyncStream<TournamentSnapshot> {
        AsyncStream { continuation in
            // The first sample event is in the middle of round 1, the others haven't started.
            continuation.yield(tournament.id == SeedData.tournaments[0].id
                               ? SeedData.liveSnapshot(now: .now)
                               : TournamentSnapshot(tournament: tournament, registrations: SeedData.sampleRegistrations))
        }
    }

    func questions(for tournament: Tournament, round: Int) async -> [LiveQuestion] { SeedData.liveQuestions }
    func join(_ play: TournamentPlay) async throws {}
    func save(_ play: TournamentPlay) async throws {}
    func collectRewards(_ snapshot: TournamentSnapshot, state: TournamentState) async -> TournamentRewards { .init() }
    func close(_ tournament: Tournament, state: TournamentState) async {}
}
