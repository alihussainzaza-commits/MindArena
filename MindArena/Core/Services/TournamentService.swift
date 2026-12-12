//
//  TournamentService.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import Foundation

// Everything the tournament screens need, for players and hosts.
protocol TournamentServiceProtocol: Sendable {
    func tournaments() async -> [Tournament]
    func progression(for tournament: Tournament) async -> [TournamentRoundStep]
    func bracket(for tournament: Tournament) async -> [BracketMatch]
    func registrations(for tournament: Tournament) async -> [TournamentRegistration]
    func submissions(for tournament: Tournament) async -> [QuizSubmission]
    func register(for tournament: Tournament) async throws -> Tournament
    func withdraw(from tournament: Tournament) async throws -> Tournament
    func publish(_ settings: TournamentSettings, hostName: String) async throws -> Tournament

    // Host side
    func hostedTournaments() async -> [Tournament]
    func update(_ tournament: Tournament, with settings: TournamentSettings) async throws -> Tournament
    func cancel(_ tournament: Tournament, reason: CancelReason) async
}

// MARK: - Test version

struct MockTournamentService: TournamentServiceProtocol {
    func tournaments() async -> [Tournament] {
        try? await Task.sleep(for: .milliseconds(250))
        return SeedData.tournaments
    }

    func progression(for tournament: Tournament) async -> [TournamentRoundStep] {
        SeedData.progression(for: tournament)
    }

    func bracket(for tournament: Tournament) async -> [BracketMatch] {
        SeedData.sampleBracket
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
}
