//
//  FairPlay.swift
//  MindArena
//
//  Created by Ali Hussain on 28/12/2026.
//

import Foundation

// Finds two players who keep giving each other wins to collect xp.
enum FairPlay {
    // This many given away matches in 24 hours and neither of them gets xp.
    static let limit = 3
    static let window: TimeInterval = 24 * 3600

    // plays: everything these two played against each other, in any tournament.
    static func isBoosting(_ plays: [TournamentPlay], now: Date) -> Bool {
        let recent = plays.filter { now.timeIntervalSince($0.joinedAt) < window }
        let matches = Dictionary(grouping: recent) { "\($0.tournamentId)-\($0.round)" }
        return matches.values.filter { wasGivenAway($0) }.count >= limit
    }

    // True if the loser didn't really play. A close or normal loss never counts.
    static func wasGivenAway(_ match: [TournamentPlay]) -> Bool {
        // Only one player came.
        guard match.count == 2 else { return match.count == 1 }
        if match.contains(where: { $0.leftAt != nil }) { return true }
        let winner = BracketBuilder.winner(scoreA: match[0].points, scoreB: match[1].points,
                                           timeA: match[0].totalTime, timeB: match[1].totalTime)
        let loser = winner == .a ? match[1] : match[0]
        guard loser.questionCount > 0 else { return false }

        // Half the questions without an answer, or tapping wrong answers very fast.
        let answered = loser.seconds.filter { $0 < Double(loser.timerSeconds) }
        if Double(answered.count) <= Double(loser.questionCount) / 2 { return true }
        let averageTime = answered.reduce(0, +) / Double(answered.count)
        return Double(loser.correct) <= Double(loser.questionCount) * 0.2 && averageTime < 3
    }
}
