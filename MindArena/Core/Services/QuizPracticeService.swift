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
    // How many times the player finished this quiz before.
    var timesPlayed = 0

    var isPerfect: Bool { total > 0 && correct == total }
    var xp: Int { XPEngine.afterReplays(XPEngine.practice(correct: correct), timesPlayed: timesPlayed) }
}

protocol QuizPracticeServiceProtocol: Sendable {
    // Empty means the questions couldn't be loaded.
    func questions(for quiz: QuizSummary, level: Difficulty) async -> [LiveQuestion]
    // How many times the player finished this quiz before this game.
    func timesPlayed(_ quiz: QuizSummary, before gameID: String) async -> Int
    func save(_ result: QuizPracticeResult) async
}

// Previews use the sample questions and don't save anything.
struct MockQuizPracticeService: QuizPracticeServiceProtocol {
    func questions(for quiz: QuizSummary, level: Difficulty) async -> [LiveQuestion] { SeedData.liveQuestions }
    func timesPlayed(_ quiz: QuizSummary, before gameID: String) async -> Int { 0 }
    func save(_ result: QuizPracticeResult) async {}
}

struct FirestoreQuizPracticeService: QuizPracticeServiceProtocol {
    func questions(for quiz: QuizSummary, level: Difficulty) async -> [LiveQuestion] {
        let questions = quiz.isRandomMix
            ? await QuestionPoolService.draw(quiz.questionCount, in: quiz.category, level: level)
            : await FirestoreRoomService().quizQuestions(quiz.id, category: quiz.category)
        QuestionPoolService.markSeen(questions)
        return questions
    }

    func timesPlayed(_ quiz: QuizSummary, before gameID: String) async -> Int {
        guard FirebaseApp.app() != nil, let uid = Auth.auth().currentUser?.uid else { return 0 }
        return await GameRecorder(userRef: Firestore.firestore().collection("users").document(uid))
            .timesPlayed(quizID: quiz.id, except: gameID)
    }

    // Practice xp only goes to totalXP, so the weekly rank doesn't change.
    func save(_ result: QuizPracticeResult) async {
        guard FirebaseApp.app() != nil, let uid = Auth.auth().currentUser?.uid else { return }
        let entry = HistoryEntry(id: result.id, title: result.quiz.title,
                                 mode: .quiz, category: result.quiz.category,
                                 placement: "Practice", points: result.points,
                                 correct: result.correct, total: result.total,
                                 xp: result.xp, date: .now, quizID: result.quiz.id)
        let event = GameEvent(mode: .quiz, category: result.quiz.category,
                              correct: result.correct, total: result.total,
                              quickCorrect: result.quickCorrect, finalDifficulty: result.difficulty,
                              isPerfect: result.isPerfect)
        let userRef = Firestore.firestore().collection("users").document(uid)
        await GameRecorder(userRef: userRef).record(entry, event: event, countsForWeek: false)
    }
}
