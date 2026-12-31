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
        "The sun is very bright",
        "My dog likes to run",
        "We eat lunch at noon",
        "He has a blue bike",
        "The baby is fast asleep",
        "I can see the moon",
        "Mum made a big cake",
        "The fish swim in the lake",
        "They play in the park",
        "Our teacher is very kind",
        "The bus is always late",
        "She wears a red hat",
        "I brush my teeth twice",
        "The cup is on the table",
        "We go to school by car",
        "My sister sings every morning",
        "The flowers smell very sweet",
        "Dad reads the news daily",
        "The cat chased a small mouse",
        "It is cold in winter",
        "I like to draw animals"
    ]
    static let medium = [
        "My brother plays football after school",
        "The library opens early on Monday",
        "Please close the door when you leave",
        "We planted three trees in the garden",
        "The train arrived ten minutes late",
        "Our class went on a trip to the museum",
        "She always drinks a glass of water before bed",
        "The children built a sandcastle on the beach",
        "My grandmother tells the best stories at night",
        "We need to buy bread and milk today",
        "The football match was cancelled because of rain",
        "He forgot his homework on the kitchen table",
        "The shop on the corner sells fresh fruit",
        "I will call you when I get home",
        "The little bird sat quietly on the fence",
        "They watched a funny film last weekend",
        "My best friend lives next to the school",
        "The doctor told him to rest for two days",
        "We visited our cousins during the holiday",
        "The new teacher speaks three different languages",
        "Please turn off the lights before you leave",
        "The baker wakes up early to make bread",
        "Our team scored two goals in the second half",
        "She painted a picture of the old bridge",
        "The plane landed safely despite the strong wind"
    ]
    static let hard = [
        "Although it was raining we still went to the beach",
        "The scientist explained why the experiment had failed",
        "If you practise every day your memory will improve",
        "The museum we visited last summer was surprisingly quiet",
        "Before the exam she reviewed every chapter twice carefully",
        "The volunteers cleaned the whole beach before the sun went down",
        "Even though he was tired he finished the race with a smile",
        "Scientists believe that the ancient city was buried by a volcano",
        "When the power went out we played board games by candlelight",
        "The library will close early because the heating system is broken",
        "After years of practice she finally won the national piano competition",
        "Most of the students agreed that the new timetable was much better",
        "If the weather stays clear tonight we might see a shooting star",
        "The young inventor designed a robot that can water plants automatically",
        "Because the bridge was being repaired the bus took a much longer route",
        "Our neighbours planted a small garden full of herbs and vegetables",
        "The museum guide explained how the pyramids were built thousands of years ago",
        "Although the test was difficult nobody in the class gave up",
        "The chef added a pinch of salt to bring out the flavour",
        "She trained every morning so that she could join the national team",
        "The documentary showed how whales travel thousands of kilometres every year",
        "Once the guests had arrived the band started playing their first song",
        "He saved his pocket money for months to buy a new telescope",
        "The traffic was so heavy that we missed the start of the film",
        "Every summer my family visits the village where my grandparents grew up"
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
