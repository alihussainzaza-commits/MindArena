//
//  MiniGameService.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 15/12/2026.
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

// The three practice mini-games in the categories.
enum MiniGameKind: String, Hashable {
    case memory, language, creativity

    var title: String {
        switch self {
        case .memory: "Memory Match"
        case .language: "Word Order"
        case .creativity: "Idea Sprint"
        }
    }

    var category: CategoryToken {
        switch self {
        case .memory: .memory
        case .language: .language
        case .creativity: .creativity
        }
    }

    var historyMode: HistoryMode {
        switch self {
        case .memory: .memory
        case .language: .language
        case .creativity: .creativity
        }
    }

    // Only these categories have a mini-game, the others use quizzes.
    init?(category: CategoryToken) {
        switch category {
        case .memory: self = .memory
        case .language: self = .language
        case .creativity: self = .creativity
        default: return nil
        }
    }
}

// What a finished mini-game gives back.
struct MiniGameResult: Hashable {
    let kind: MiniGameKind
    let difficulty: Difficulty
    // Rounds done right, e.g. pairs found first try or sentences in order.
    let correct: Int
    let total: Int
    let isPerfect: Bool

    var xp: Int { XPEngine.miniGame(perfect: isPerfect) }
}

protocol MiniGameServiceProtocol: Sendable {
    func save(_ result: MiniGameResult) async
}

// Previews and tests don't save anything.
struct MockMiniGameService: MiniGameServiceProtocol {
    func save(_ result: MiniGameResult) async {}
}

// Saves the game to users/{uid}/history, moves the badges on and adds the xp.
struct FirestoreMiniGameService: MiniGameServiceProtocol {
    private var db: Firestore { Firestore.firestore() }

    func save(_ result: MiniGameResult) async {
        guard FirebaseApp.app() != nil, let uid = Auth.auth().currentUser?.uid else { return }
        let userRef = db.collection("users").document(uid)
        let entry = HistoryEntry(id: UUID().uuidString, title: result.kind.title,
                                 mode: result.kind.historyMode, category: result.kind.category,
                                 placement: "Practice", points: result.correct * 100,
                                 correct: result.correct, total: result.total,
                                 xp: result.xp, date: .now)

        let batch = db.batch()
        batch.setData(FirestoreProgressService.encode(entry),
                      forDocument: userRef.collection("history").document(entry.id))
        let badges = userRef.collection("badges")
        batch.setData(["current": FieldValue.increment(Int64(1))],
                      forDocument: badges.document(BadgeID.curiousMind.rawValue), merge: true)
        if result.kind == .memory && result.isPerfect {
            batch.setData(["current": 1], forDocument: badges.document(BadgeID.memoryMaster.rawValue), merge: true)
        }
        if result.kind == .language && result.isPerfect {
            batch.setData(["current": FieldValue.increment(Int64(1))],
                          forDocument: badges.document(BadgeID.wordWizard.rawValue), merge: true)
        }
        try? await batch.commit()

        // Practice xp only goes to totalXP, so the weekly rank doesn't change.
        let total = (try? await userRef.getDocument().data()?["totalXP"] as? Int) ?? 0
        let newTotal = total + result.xp
        try? await userRef.updateData(["totalXP": newTotal, "level": LevelSystem.level(for: newTotal)])
    }
}
