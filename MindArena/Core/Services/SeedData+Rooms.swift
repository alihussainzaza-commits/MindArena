//
//  SeedData+Rooms.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import Foundation

extension SeedData {
    // Other players who show up in rooms and standings.
    static let roomRegulars: [RoomPlayer] = [
        RoomPlayer(id: "sam", nickname: "Sam Patel", level: 8, isReady: true),
        RoomPlayer(id: "jo", nickname: "Jo Chen", level: 6, isReady: true),
        RoomPlayer(id: "lee", nickname: "Lee Kim", level: 9, isReady: true),
        RoomPlayer(id: "mia", nickname: "Mia Torres", level: 10, isReady: true),
        RoomPlayer(id: "noah", nickname: "Noah Ali", level: 7, isReady: false)
    ]

    static let rooms: [GameRoom] = [
        GameRoom(id: "room-mind42", code: "MIND42", name: "Mind Sprint",
                 hostName: "Maya", quizTitle: "Mind Sprint", category: .reasoning,
                 questionCount: 10, timerSeconds: 20, maxPlayers: 4,
                 players: Array(roomRegulars.prefix(3))),
        GameRoom(id: "room-memo88", code: "MEMO88", name: "Memory Match",
                 hostName: "Maya", quizTitle: "Memory Match", category: .memory,
                 questionCount: 8, timerSeconds: 0, maxPlayers: 6,
                 players: [roomRegulars[3]]),
        GameRoom(id: "room-word17", code: "WORD17", name: "Word Masters warm-up",
                 hostName: "Maya", quizTitle: "Word Masters", category: .language,
                 questionCount: 12, timerSeconds: 20, maxPlayers: 8,
                 players: [roomRegulars[1], roomRegulars[4]]),
        GameRoom(id: "room-genk55", code: "GENK55", name: "World Tour",
                 hostName: "Maya", quizTitle: "World Tour", category: .general,
                 questionCount: 10, timerSeconds: 25, maxPlayers: 4,
                 players: [roomRegulars[0]]),
        GameRoom(id: "room-priv01", code: "PRIV01", name: "Class 3B revision",
                 hostName: "Maya", quizTitle: "Pattern Builder", category: .reasoning,
                 questionCount: 8, timerSeconds: 20, maxPlayers: 10,
                 visibility: .private, players: [])
    ]

    // Maya's live game: MIND42 on question 4 with four players.
    static let liveHostedRoom = GameRoom(
        id: "room-mind42-live", code: "MIND42", name: "Mind Sprint",
        hostName: "Maya", quizTitle: "Mind Sprint", category: .reasoning,
        questionCount: 10, timerSeconds: 20, maxPlayers: 4, status: .live,
        players: [
            RoomPlayer(id: "alex", nickname: "Alex Morgan", level: 7, isReady: true, score: 1240),
            RoomPlayer(id: "sam", nickname: "Sam Patel", level: 8, isReady: true, score: 1380, hasAnswered: true),
            RoomPlayer(id: "jo", nickname: "Jo Chen", level: 6, isReady: true, score: 1090, hasAnswered: true),
            RoomPlayer(id: "lee", nickname: "Lee Kim", level: 9, isReady: true, score: 980)
        ],
        currentQuestion: 4
    )

    static let hostDashboard = HostDashboard(
        liveGames: 1, scheduledEvents: 2, playersToday: 18,
        liveRoom: liveHostedRoom, liveQuestion: 4,
        upcoming: [
            HostEventSummary(id: "campus-cup", name: "Campus Cup",
                             schedule: "Sat, Jan 2 · 6:00 PM", status: "24 of 32 registered"),
            HostEventSummary(id: "brain-bowl", name: "Weekend Brain Bowl",
                             schedule: "Sun, Jan 3 · 4:00 PM", status: "Registration open")
        ]
    )

    // The Mind Sprint result from the prototype: Alex comes 2nd of 4.
    static func sampleResult(for room: GameRoom) -> MatchResult {
        MatchResult(
            quizTitle: room.quizTitle,
            points: 1240, correct: 8, total: room.questionCount, xpEarned: 180,
            badgeTitle: "Quick Thinker",
            badgeDetail: "5 correct answers in under 10 seconds. View your badges in Progress.",
            standings: [
                MatchStanding(id: "sam", place: 1, name: "Sam Patel", points: 1380),
                MatchStanding(id: "alex", place: 2, name: "Alex Morgan", points: 1240, isCurrentUser: true),
                MatchStanding(id: "jo", place: 3, name: "Jo Chen", points: 1090),
                MatchStanding(id: "lee", place: 4, name: "Lee Kim", points: 980)
            ],
            strengthTip: "Your strength: number sequences. Practice logic puzzles to improve your accuracy."
        )
    }

    static let sampleReview: [AnswerReviewItem] = [
        AnswerReviewItem(id: "q1", number: 1,
                         question: "What comes next in the sequence? 2, 4, 8, 16, ?",
                         options: ["24", "30", "32", "64"], correctIndex: 2, chosenIndex: 2,
                         explanation: "Double the previous number."),
        AnswerReviewItem(id: "q2", number: 2,
                         question: "What comes next in the sequence? 3, 6, 12, 24, ?",
                         options: ["36", "42", "48", "60"], correctIndex: 2, chosenIndex: 0,
                         explanation: "Multiply 24 by 2."),
        AnswerReviewItem(id: "q3", number: 3,
                         question: "Which number comes next? 1, 4, 9, 16, ?",
                         options: ["20", "25", "27", "32"], correctIndex: 1, chosenIndex: nil,
                         explanation: "The sequence contains square numbers.")
    ]
}
