//
//  QuizPracticeService.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 24/12/2026.
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

// What a finished practice quiz gives back.
struct QuizPracticeResult: Hashable {
    // Made once per game, so the same game can't be saved twice.
    let id: String
    let quiz: QuizSummary
    let difficulty: Difficulty
    let points: Int
    let correct: Int
    let total: Int
    let quickCorrect: Int

    var isPerfect: Bool { total > 0 && correct == total }
    var xp: Int { XPEngine.practice(correct: correct) }
}

protocol QuizPracticeServiceProtocol: Sendable {
    // Empty means the questions couldn't be loaded.
    func questions(for quiz: QuizSummary) async -> [LiveQuestion]
    func save(_ result: QuizPracticeResult) async
}

// Previews use the sample questions and don't save anything.
struct MockQuizPracticeService: QuizPracticeServiceProtocol {
    func questions(for quiz: QuizSummary) async -> [LiveQuestion] { SeedData.liveQuestions }
    func save(_ result: QuizPracticeResult) async {}
}

struct FirestoreQuizPracticeService: QuizPracticeServiceProtocol {
    // The room service already reads a quiz's questions, so describe the quiz as a room.
    func questions(for quiz: QuizSummary) async -> [LiveQuestion] {
        var room = GameRoom(id: "practice-\(quiz.id)", code: "", name: quiz.title,
                            hostName: quiz.creatorName, quizTitle: quiz.title, category: quiz.category,
                            questionCount: quiz.questionCount, timerSeconds: quiz.timePerQuestion, maxPlayers: 1)
        room.quizId = quiz.id
        return await FirestoreRoomService().questions(for: room)
    }

    // Practice xp only goes to totalXP, so the weekly rank doesn't change.
    func save(_ result: QuizPracticeResult) async {
        guard FirebaseApp.app() != nil, let uid = Auth.auth().currentUser?.uid else { return }
        let entry = HistoryEntry(id: result.id, title: result.quiz.title,
                                 mode: .quiz, category: result.quiz.category,
                                 placement: "Practice", points: result.points,
                                 correct: result.correct, total: result.total,
                                 xp: result.xp, date: .now)
        let event = GameEvent(mode: .quiz, category: result.quiz.category,
                              correct: result.correct, total: result.total,
                              quickCorrect: result.quickCorrect, isPerfect: result.isPerfect)
        let userRef = Firestore.firestore().collection("users").document(uid)
        await GameRecorder(userRef: userRef).record(entry, event: event, countsForWeek: false)
    }
}
