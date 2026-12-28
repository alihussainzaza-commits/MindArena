//
//  TournamentPlay.swift
//  MindArena
//
//  Created by Ali Hussain on 28/12/2026.
//

import Foundation

// One player's side of one tournament match. Each player saves their own,
// and the bracket is worked out from everyone's.
struct TournamentPlay: Identifiable, Hashable {
    let tournamentId: String
    let round: Int
    let uid: String
    var opponentId: String
    var questionCount: Int
    var timerSeconds: Int
    var joinedAt: Date
    // One value for each question that is over. Running out of time counts as wrong.
    var results: [Bool] = []
    var seconds: [Double] = []
    var points = 0
    var finishedAt: Date?
    // Set when the player gives up the match.
    var leftAt: Date?

    var id: String { Self.id(tournament: tournamentId, round: round, uid: uid) }
    var correct: Int { results.filter { $0 }.count }

    static func id(tournament: String, round: Int, uid: String) -> String {
        "\(tournament)_r\(round)_\(uid)"
    }

    // The same for both players, so all the matches between two people can be found.
    var pairKey: String { Self.pairKey(uid, opponentId) }
    static func pairKey(_ a: String, _ b: String) -> String { [a, b].sorted().joined(separator: "|") }

    // Unanswered questions count as the full time.
    var totalTime: Double {
        BracketBuilder.totalTime(answers: seconds, questions: questionCount, timer: timerSeconds)
    }
}

// Everything a phone needs to work out where a tournament is up to.
struct TournamentSnapshot {
    var tournament: Tournament
    var registrations: [TournamentRegistration] = []
    var plays: [TournamentPlay] = []
    // Events played before the rounds were automatic have their bracket saved.
    var savedMatches: [BracketMatch] = []

    func state(at now: Date) -> TournamentState {
        if !savedMatches.isEmpty { return TournamentState(phase: .finished, matches: savedMatches) }
        return TournamentEngine.state(startAt: tournament.startAt, registrations: registrations, plays: plays,
                                      schedule: tournament.schedule, now: now)
    }

    func play(of uid: String?, round: Int) -> TournamentPlay? {
        plays.first { $0.uid == uid && $0.round == round }
    }
}
