//
//  SeedData+Tournaments.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import Foundation

extension SeedData {
    // Demo week dates (2–4 Jan 2027) in the device's time zone.
    private static func demoDate(day: Int, hour: Int, minute: Int = 0) -> Date {
        let components = DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute)
        return Calendar.current.date(from: components) ?? .now
    }

    static let tournaments: [Tournament] = [
        Tournament(id: "campus-cup", name: "Campus Cup", hostName: "Maya",
                   quizTitle: "Mind Sprint", category: .reasoning,
                   maxPlayers: 32, registeredCount: 24,
                   startAt: demoDate(day: 2, hour: 18), isRegistered: true),
        Tournament(id: "word-masters", name: "Word Masters", hostName: "Maya",
                   quizTitle: "Word Masters", category: .language,
                   maxPlayers: 16, registeredCount: 9,
                   startAt: demoDate(day: 3, hour: 14), rewardBadge: "Word Wizard"),
        Tournament(id: "brain-bowl", name: "Weekend Brain Bowl", hostName: "Maya",
                   quizTitle: "World Tour", category: .general,
                   maxPlayers: 32, registeredCount: 8,
                   startAt: demoDate(day: 3, hour: 16), status: .scheduled),
        Tournament(id: "autumn-logic", name: "Autumn Logic Cup", hostName: "Maya",
                   quizTitle: "Logic Ladder", category: .reasoning,
                   maxPlayers: 8, registeredCount: 8,
                   startAt: Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 21, hour: 17)) ?? .now,
                   status: .completed, isRegistered: true)
    ]

    // A slice of the Campus Cup bracket around Alex's branch.
    static let sampleBracket: [BracketMatch] = [
        BracketMatch(id: "r1-1", round: 1, playerA: "Alex Morgan", playerB: "Lee Kim", winner: "Alex Morgan"),
        BracketMatch(id: "r1-2", round: 1, playerA: "Jo Chen", playerB: "Noah Ali", winner: "Jo Chen"),
        BracketMatch(id: "r1-3", round: 1, playerA: "Sam Patel", playerB: "Bye", winner: "Sam Patel", isBye: true),
        BracketMatch(id: "r1-4", round: 1, playerA: "Mia Torres", playerB: "Ava Reed", winner: "Mia Torres"),
        BracketMatch(id: "r2-1", round: 2, playerA: "Alex Morgan", playerB: "Jo Chen"),
        BracketMatch(id: "r2-2", round: 2, playerA: "Sam Patel", playerB: "Mia Torres"),
        BracketMatch(id: "r3-1", round: 3, playerA: nil, playerB: nil)
    ]

    static let sampleRegistrations: [TournamentRegistration] = [
        TournamentRegistration(id: "alex", name: "Alex Morgan"),
        TournamentRegistration(id: "jo", name: "Jo Chen"),
        TournamentRegistration(id: "sam", name: "Sam Patel"),
        TournamentRegistration(id: "mia", name: "Mia Torres"),
        TournamentRegistration(id: "lee", name: "Lee Kim"),
        TournamentRegistration(id: "noah", name: "Noah Ali")
    ]

    static let sampleSubmissions: [QuizSubmission] = [
        QuizSubmission(id: "sub-1", quizTitle: "Mind Sprint", creatorName: "Nina Park", questionCount: 10),
        QuizSubmission(id: "sub-2", quizTitle: "Pattern Builder", creatorName: "Nina Park", questionCount: 8)
    ]

    // A tournament in the middle of round 1, for previews: Alex is done and waits for the others.
    static func liveSnapshot(now: Date) -> TournamentSnapshot {
        var event = tournaments[0]
        event.startAt = now.addingTimeInterval(-70)
        event.status = .live
        func play(_ uid: String, vs opponent: String, _ results: [Bool], done: Bool) -> TournamentPlay {
            TournamentPlay(tournamentId: event.id, round: 1, uid: uid, opponentId: opponent,
                           questionCount: 10, timerSeconds: 20, joinedAt: event.startAt,
                           results: results, seconds: results.map { _ in 5 },
                           points: results.filter { $0 }.count * 450,
                           finishedAt: done ? now.addingTimeInterval(-5) : nil)
        }
        let good = [true, true, false, true, true, true, true, false, true, true]
        let bad = [true, false, false, true, false, true, false, false, true, false]
        return TournamentSnapshot(tournament: event, registrations: [
            .init(id: "alex", name: "Alex Morgan"), .init(id: "jo", name: "Jo Chen"),
            .init(id: "lee", name: "Lee Kim"), .init(id: "noah", name: "Noah Ali")
        ], plays: [
            play("alex", vs: "noah", good, done: true), play("noah", vs: "alex", bad, done: true),
            play("jo", vs: "lee", Array(good.prefix(6)), done: false), play("lee", vs: "jo", Array(bad.prefix(4)), done: false)
        ])
    }
}
