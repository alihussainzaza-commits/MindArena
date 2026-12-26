//
//  LanguageGame.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 15/12/2026.
//

import Foundation
import Observation

// One sentence to put back in order. Words have ids so repeated words
// like "the" can still be told apart.
struct WordOrderRound {
    struct Word: Identifiable, Hashable {
        let id: Int
        let text: String
    }

    let sentence: [Word]
    private(set) var pool: [Word]
    private(set) var answer: [Word] = []
    private(set) var usedHint = false

    init(_ text: String, shuffled: Bool = true) {
        let words = text.split(separator: " ").enumerated().map { Word(id: $0.offset, text: String($0.element)) }
        sentence = words
        var mixed = words
        if shuffled {
            // Make sure the shuffle isn't already the answer.
            while mixed.count > 1 && mixed == words { mixed.shuffle() }
        }
        pool = mixed
    }

    var isComplete: Bool { pool.isEmpty }
    // Compared by text, so swapping two "the"s still counts.
    var isCorrect: Bool { answer.map(\.text) == sentence.map(\.text) }

    mutating func pick(_ word: Word) {
        guard let index = pool.firstIndex(of: word) else { return }
        answer.append(pool.remove(at: index))
    }

    mutating func unpick(_ word: Word) {
        guard let index = answer.firstIndex(of: word) else { return }
        pool.append(answer.remove(at: index))
    }

    // Removes wrong words from the end, then adds the next right one.
    mutating func hint() {
        usedHint = true
        while !answer.isEmpty && answer.map(\.text) != Array(sentence.prefix(answer.count)).map(\.text) {
            pool.append(answer.removeLast())
        }
        let next = sentence[answer.count].text
        if let word = pool.first(where: { $0.text == next }) { pick(word) }
    }

    mutating func reset() {
        pool.append(contentsOf: answer)
        answer.removeAll()
    }
}

@Observable @MainActor
final class LanguageGameViewModel {
    enum Feedback { case none, correct, wrong }

    let difficulty: Difficulty
    private(set) var rounds: [WordOrderRound] = []
    private(set) var index = 0
    private(set) var feedback: Feedback = .none
    private(set) var result: MiniGameResult?
    // Rounds solved on the first check without a hint.
    private(set) var firstTry = 0
    private var checkedOnce = false
    private let service: MiniGameServiceProtocol

    init(difficulty: Difficulty, service: MiniGameServiceProtocol? = nil) {
        self.difficulty = difficulty
        self.service = service ?? FirestoreMiniGameService()
        restart()
    }

    var round: WordOrderRound { rounds[index] }
    var isLastRound: Bool { index == rounds.count - 1 }

    func pick(_ word: WordOrderRound.Word) {
        rounds[index].pick(word)
        feedback = .none
    }

    func unpick(_ word: WordOrderRound.Word) {
        rounds[index].unpick(word)
        feedback = .none
    }

    func hint() {
        rounds[index].hint()
        feedback = .none
    }

    func check() {
        let correct = round.isCorrect
        if correct && !checkedOnce && !round.usedHint { firstTry += 1 }
        checkedOnce = true
        feedback = correct ? .correct : .wrong
    }

    func next() async {
        guard feedback == .correct, result == nil else { return }
        if isLastRound {
            let finished = MiniGameResult(kind: .language, difficulty: difficulty,
                                          correct: firstTry, total: rounds.count,
                                          isPerfect: firstTry == rounds.count)
            result = finished
            await service.save(finished)
        } else {
            index += 1
            feedback = .none
            checkedOnce = false
        }
    }

    func restart() {
        rounds = LanguageSentences.pick(for: difficulty).map { WordOrderRound($0) }
        index = 0
        firstTry = 0
        checkedOnce = false
        feedback = .none
        result = nil
    }
}

// Sentences for the game. Harder levels have longer sentences and more rounds.
enum LanguageSentences {
    static let easy = [
        "The cat sleeps all day",
        "We read a good book",
        "Birds fly in the sky",
        "She drinks warm tea",
        "The sun is very bright"
    ]
    static let medium = [
        "My brother plays football after school",
        "The library opens early on Monday",
        "Please close the door when you leave",
        "We planted three trees in the garden",
        "The train arrived ten minutes late"
    ]
    static let hard = [
        "Although it was raining we still went to the beach",
        "The scientist explained why the experiment had failed",
        "If you practise every day your memory will improve",
        "The museum we visited last summer was surprisingly quiet",
        "Before the exam she reviewed every chapter twice carefully"
    ]

    static func rounds(for difficulty: Difficulty) -> Int {
        switch difficulty {
        case .easy: 3
        case .medium: 4
        case .hard: 5
        }
    }

    static func pick(for difficulty: Difficulty) -> [String] {
        let list = switch difficulty {
        case .easy: easy
        case .medium: medium
        case .hard: hard
        }
        return Array(list.shuffled().prefix(rounds(for: difficulty)))
    }
}
