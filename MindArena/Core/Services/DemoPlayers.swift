//
//  DemoPlayers.swift
//  MindArena
//
//  Created by Hamza on 30/12/2026.
//

import Foundation
import FirebaseFirestore

// Fake players the admin can add to a room for the demo. They have no phone,
// so the host's phone answers for them during the game.
enum DemoPlayers {
    // Fake ids start with this, real players have a Firebase uid.
    static let prefix = "demo-"

    static let names = [
        "Sam Patel", "Jo Chen", "Lee Kim", "Mia Torres", "Noah Ali", "Ava Reed", "Omar Haddad", "Lina Saleh",
        "Zara Khan", "Ethan Brooks", "Sara Ahmed", "Leo Martins", "Hana Yusuf", "Ryan Cole", "Kai Nguyen", "Nora Hassan"
    ]

    static func isDemo(_ id: String) -> Bool { id.hasPrefix(prefix) }

    // The next name nobody in the room has yet.
    static func nextPlayer(in room: GameRoom) -> RoomPlayer? {
        let taken = Set((room.players + room.removedPlayers).map(\.id))
        guard let name = names.first(where: { !taken.contains(id(for: $0)) }) else { return nil }
        return RoomPlayer(id: id(for: name), nickname: name, level: Int.random(in: 2...9), isReady: true)
    }

    private static func id(for name: String) -> String {
        prefix + name.lowercased().replacingOccurrences(of: " ", with: "-")
    }

    // How a fake player answers one question, the same way Atlas does.
    static func plan(for question: LiveQuestion, timerSeconds: Int) -> BotEngine.Plan {
        var generator = SystemRandomNumberGenerator()
        // Without a timer they still answer within 15 s.
        return BotEngine(start: question.difficulty)
            .plan(for: question, timerSeconds: timerSeconds > 0 ? timerSeconds : 15, using: &generator)
    }
}

// Only the admin can write other people's player docs (see firestore.rules).
extension FirestoreRoomService {
    func addDemoPlayer(_ player: RoomPlayer, to room: GameRoom) async throws {
        try await Firestore.firestore().collection("rooms").document(room.id)
            .collection("players").document(player.id).setData([
                "nickname": player.nickname,
                "level": player.level,
                "isReady": true,
                "score": 0,
                "correctCount": 0,
                "status": PlayerConnection.connected.rawValue,
                "joinedAt": FieldValue.serverTimestamp()
            ])
    }

    // Just the score, a fake player can't write to answers.
    func answerAsDemo(playerID: String, questionIndex: Int, points: Int, isCorrect: Bool, in room: GameRoom) async {
        try? await Firestore.firestore().collection("rooms").document(room.id)
            .collection("players").document(playerID).updateData([
                "score": FieldValue.increment(Int64(points)),
                "correctCount": FieldValue.increment(Int64(isCorrect ? 1 : 0)),
                "answeredIndex": questionIndex
            ])
    }
}
