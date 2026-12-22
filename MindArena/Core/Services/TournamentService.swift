//
//  TournamentService.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import Foundation

// Why an event couldn't be changed.
enum TournamentError: LocalizedError {
    case notFound, alreadyStarted, tooManyPlayers

    var errorDescription: String? {
        switch self {
        case .notFound: "This tournament doesn't exist any more."
        case .alreadyStarted: "This tournament has already started, so it can't be edited."
        case .tooManyPlayers: "More players have registered than the new limit allows."
        }
    }
}

// Everything the tournament screens need, for players and hosts.
protocol TournamentServiceProtocol: Sendable {
    func tournaments() async -> [Tournament]
    func progression(for tournament: Tournament) async -> [TournamentRoundStep]
    func bracket(for tournament: Tournament) async -> [BracketMatch]
    func registrations(for tournament: Tournament) async -> [TournamentRegistration]
    func submissions(for tournament: Tournament) async -> [QuizSubmission]
    func register(for tournament: Tournament) async throws -> Tournament
    func withdraw(from tournament: Tournament) async throws -> Tournament
    func checkIn(to tournament: Tournament) async throws -> Tournament
    // The same event with its newest status and places.
    func refresh(_ tournament: Tournament) async -> Tournament
    func publish(_ settings: TournamentSettings, hostName: String) async throws -> Tournament

    // Host side
    func hostedTournaments() async -> [Tournament]
    func update(_ tournament: Tournament, with settings: TournamentSettings) async throws -> Tournament
    func cancel(_ tournament: Tournament, reason: CancelReason) async

    // Running the rounds. The host opens a room for each match and finishes it
    // once the players are done, then winners move on.
    func start(_ tournament: Tournament) async -> [BracketMatch]
    func openRoom(for match: BracketMatch, in tournament: Tournament) async throws -> GameRoom
    func finish(_ match: BracketMatch, in tournament: Tournament) async -> [BracketMatch]
    // Decides a match where someone hasn't checked in, so nobody waits for them.
    func giveNoShow(_ match: BracketMatch, in tournament: Tournament) async -> [BracketMatch]
    // The signed-in player's next match that has a room open.
    func myMatch(in tournament: Tournament) async -> BracketMatch?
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

    func checkIn(to tournament: Tournament) async throws -> Tournament {
        try await Task.sleep(for: .milliseconds(300))
        var updated = tournament
        updated.isCheckedIn = true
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

    // Sample version: round 1 from the sample registrations, and player A wins.
    func start(_ tournament: Tournament) async -> [BracketMatch] {
        BracketBuilder.firstRound(SeedData.sampleRegistrations.map { .init(id: $0.id, name: $0.name) })
    }

    func openRoom(for match: BracketMatch, in tournament: Tournament) async throws -> GameRoom {
        var room = SeedData.rooms[0]
        room.name = "\(tournament.name) · \(match.playerA ?? "") vs \(match.playerB ?? "")"
        room.maxPlayers = 2
        return room
    }

    func finish(_ match: BracketMatch, in tournament: Tournament) async -> [BracketMatch] {
        var matches = await start(tournament)
        if let index = matches.firstIndex(where: { $0.id == match.id }) {
            matches[index].decide(.a)
        }
        return BracketBuilder.advance(matches)
    }

    func giveNoShow(_ match: BracketMatch, in tournament: Tournament) async -> [BracketMatch] {
        await finish(match, in: tournament)
    }

    func myMatch(in tournament: Tournament) async -> BracketMatch? { nil }
}
