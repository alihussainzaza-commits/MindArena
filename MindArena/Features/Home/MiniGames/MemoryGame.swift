//
//  MemoryGame.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 15/12/2026.
//

import Foundation
import Observation

// The rules of the memory game, with no UI so it is easy to test.
struct MemoryBoard {
    struct Card: Identifiable, Hashable {
        let id: Int
        let symbol: String
        var isFaceUp = false
        var isMatched = false
    }

    enum FlipOutcome: Equatable {
        case ignored, first, match, mismatch
    }

    static let symbols = ["star.fill", "heart.fill", "bolt.fill", "leaf.fill", "moon.fill",
                          "flame.fill", "globe", "lightbulb.fill", "puzzlepiece.fill", "crown.fill"]

    private(set) var cards: [Card]
    private(set) var mismatches = 0
    private(set) var moves = 0
    // The first card of the current turn, if one is open.
    private var openIndex: Int?

    // Harder levels have more pairs to remember.
    static func pairs(for difficulty: Difficulty) -> Int {
        switch difficulty {
        case .easy: 3
        case .medium: 6
        case .hard: 8
        }
    }

    init(pairs: Int, shuffled: Bool = true) {
        let picked = Array(Self.symbols.prefix(pairs))
        var deck = (picked + picked).enumerated().map { Card(id: $0.offset, symbol: $0.element) }
        if shuffled { deck.shuffle() }
        cards = deck
    }

    var pairCount: Int { cards.count / 2 }
    var isFinished: Bool { cards.allSatisfy(\.isMatched) }
    // True while two different cards are showing and waiting to turn back.
    var needsHide: Bool { cards.filter { $0.isFaceUp && !$0.isMatched }.count == 2 }

    mutating func flip(_ index: Int) -> FlipOutcome {
        guard cards.indices.contains(index), !needsHide,
              !cards[index].isFaceUp, !cards[index].isMatched else { return .ignored }
        cards[index].isFaceUp = true

        guard let first = openIndex else {
            openIndex = index
            return .first
        }
        openIndex = nil
        moves += 1
        if cards[first].symbol == cards[index].symbol {
            cards[first].isMatched = true
            cards[index].isMatched = true
            return .match
        }
        mismatches += 1
        return .mismatch
    }

    // Turns the two wrong cards back over.
    mutating func hideUnmatched() {
        for index in cards.indices where !cards[index].isMatched {
            cards[index].isFaceUp = false
        }
    }
}

@Observable @MainActor
final class MemoryGameViewModel {
    let difficulty: Difficulty
    private(set) var board: MemoryBoard
    private(set) var result: MiniGameResult?
    private let service: MiniGameServiceProtocol

    init(difficulty: Difficulty, service: MiniGameServiceProtocol? = nil) {
        self.difficulty = difficulty
        self.service = service ?? FirestoreMiniGameService()
        board = MemoryBoard(pairs: MemoryBoard.pairs(for: difficulty))
    }

    func tap(_ index: Int) async {
        let outcome = board.flip(index)
        if outcome == .mismatch {
            // Give the player a moment to see both cards.
            try? await Task.sleep(for: .milliseconds(800))
            board.hideUnmatched()
        }
        if board.isFinished && result == nil { await finish() }
    }

    var resultDetail: String {
        "All \(board.pairCount) pairs in \(board.moves) moves · \(board.mismatches) mismatches."
    }

    func restart() {
        board = MemoryBoard(pairs: MemoryBoard.pairs(for: difficulty))
        result = nil
    }

    private func finish() async {
        let pairs = board.pairCount
        let finished = MiniGameResult(kind: .memory, difficulty: difficulty,
                                      correct: max(0, pairs - board.mismatches), total: pairs,
                                      isPerfect: board.mismatches == 0)
        result = finished
        await service.save(finished)
    }
}
