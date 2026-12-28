//
//  TournamentEngine.swift
//  MindArena
//
//  Created by Ali Hussain on 28/12/2026.
//

import Foundation

// How long each part of a round takes.
struct TournamentSchedule: Hashable {
    var questions: Int
    var timerSeconds: Int

    // Players have this long to open the tournament before they lose the match.
    static let joinWindow: TimeInterval = 60
    // How long the right answer stays on screen.
    static let feedback: TimeInterval = 3
    // Rest between two rounds.
    static let breakTime: TimeInterval = 15

    // The longest a round can take. It ends sooner when every match is over.
    // The last 10 seconds are for slow networks.
    var roundLength: TimeInterval {
        Self.joinWindow + Double(questions) * (Double(timerSeconds) + Self.feedback) + 10
    }

    var roundMinutes: Int { Int((roundLength / 60).rounded(.up)) }
}

// Where a tournament is up to at one moment.
struct TournamentState: Equatable {
    enum Phase: Equatable {
        case upcoming
        case notEnoughPlayers
        case playing(round: Int)
        // The next round starts by itself at roundStart.
        case rest(nextRound: Int)
        case finished
    }

    var phase: Phase
    var matches: [BracketMatch] = []
    var roundStart: Date = .distantPast
    var roundEnd: Date = .distantPast
    // When each match was decided.
    var decidedAt: [String: Date] = [:]

    var totalRounds: Int { matches.map(\.round).max() ?? 0 }

    // The match this player should be in now, if it isn't over.
    func currentMatch(of uid: String?) -> BracketMatch? {
        guard case .playing(let round) = phase, let uid else { return nil }
        return matches.first {
            $0.round == round && $0.isReady && !$0.isDecided && ($0.playerAId == uid || $0.playerBId == uid)
        }
    }

    // True once this player has lost a match.
    func isOut(_ uid: String?) -> Bool {
        guard let uid else { return false }
        return matches.contains {
            $0.isDecided && ($0.playerAId == uid || $0.playerBId == uid) && $0.winnerId != uid
        }
    }

    var status: TournamentStatus {
        switch phase {
        case .upcoming: .registrationOpen
        case .notEnoughPlayers: .cancelled
        case .playing, .rest: .live
        case .finished: .completed
        }
    }
}

// Runs the tournament without a host or a server. It only uses the start time, the
// registrations and what each player saved, so every phone gets the same bracket.
enum TournamentEngine {
    static func state(startAt: Date, registrations: [TournamentRegistration], plays: [TournamentPlay],
                      schedule: TournamentSchedule, now: Date) -> TournamentState {
        // Players the host removed before the start don't get a place.
        let players = registrations.filter { ($0.removedAt ?? .distantFuture) > startAt }
        var matches = BracketBuilder.firstRound(players.map { .init(id: $0.id, name: $0.name) })
        guard now >= startAt else {
            return TournamentState(phase: .upcoming, matches: matches, roundStart: startAt)
        }
        guard !matches.isEmpty else { return TournamentState(phase: .notEnoughPlayers) }

        let removals = Dictionary(uniqueKeysWithValues: registrations.compactMap { player in
            player.removedAt.map { (player.id, $0) }
        })
        var decidedAt: [String: Date] = [:]
        var start = startAt

        for round in 1...(matches.map(\.round).max() ?? 1) {
            let end = start.addingTimeInterval(schedule.roundLength)
            guard now >= start else {
                return TournamentState(phase: .rest(nextRound: round), matches: matches,
                                       roundStart: start, roundEnd: end, decidedAt: decidedAt)
            }
            var isOver = true
            var lastDecision = start
            for index in matches.indices where matches[index].round == round && matches[index].isReady && !matches[index].isDecided {
                let sideA = Side(uid: matches[index].playerAId, round: round, plays: plays, removals: removals, start: start, now: now)
                let sideB = Side(uid: matches[index].playerBId, round: round, plays: plays, removals: removals, start: start, now: now)
                if let (winner, time) = decide(sideA, sideB, end: end, now: now) {
                    matches[index].decide(winner)
                    decidedAt[matches[index].id] = time
                    lastDecision = max(lastDecision, time)
                } else {
                    isOver = false
                }
            }
            // Early winners already show in the next round while the others play.
            matches = BracketBuilder.advance(matches)
            guard isOver else {
                return TournamentState(phase: .playing(round: round), matches: matches,
                                       roundStart: start, roundEnd: end, decidedAt: decidedAt)
            }
            start = lastDecision.addingTimeInterval(TournamentSchedule.breakTime)
        }
        return TournamentState(phase: .finished, matches: matches, roundStart: start, roundEnd: start, decidedAt: decidedAt)
    }

    // What is known about one player in a match.
    private struct Side {
        let play: TournamentPlay?
        // When they were out of the match: absent, left, or removed by the host.
        let goneAt: Date?

        init(uid: String?, round: Int, plays: [TournamentPlay], removals: [String: Date], start: Date, now: Date) {
            let joinBy = start.addingTimeInterval(TournamentSchedule.joinWindow)
            let found = plays.first { $0.uid == uid && $0.round == round }
            // Joining late is the same as not being there.
            play = found.flatMap { $0.joinedAt <= joinBy ? $0 : nil }
            var times: [Date] = []
            // A few extra seconds, in case their join is still on its way.
            if play == nil && now > joinBy.addingTimeInterval(3) { times.append(joinBy) }
            if let left = play?.leftAt { times.append(left) }
            if let removed = uid.flatMap({ removals[$0] }), removed <= now { times.append(max(removed, start)) }
            goneAt = times.min()
        }
    }

    // Who won and when, or nil while the match is still going.
    private static func decide(_ a: Side, _ b: Side, end: Date, now: Date) -> (MatchSide, Date)? {
        // Someone who is gone loses as soon as the other player is there.
        switch (a.goneAt, b.goneAt) {
        case (let goneA?, let goneB?):
            if a.play == nil && b.play == nil { return (.nobody, max(goneA, goneB)) }
            return goneA <= goneB ? (.b, goneA) : (.a, goneB)
        case (let goneA?, nil):
            // Without a play they may still be on the way, so wait for them.
            guard let other = b.play else { return nil }
            return (.b, max(goneA, other.joinedAt))
        case (nil, let goneB?):
            guard let other = a.play else { return nil }
            return (.a, max(goneB, other.joinedAt))
        case (nil, nil):
            break
        }
        guard let playA = a.play, let playB = b.play else { return nil }
        let winner = BracketBuilder.winner(scoreA: playA.points, scoreB: playB.points,
                                           timeA: playA.totalTime, timeB: playB.totalTime)
        if let doneA = playA.finishedAt, let doneB = playB.finishedAt, max(doneA, doneB) <= end {
            return (winner, max(doneA, doneB))
        }
        // Time is up, so it's decided with the answers they have.
        return now >= end ? (winner, end) : nil
    }
}
