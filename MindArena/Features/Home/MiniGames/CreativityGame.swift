//
//  CreativityGame.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 15/12/2026.
//

import Foundation
import Observation

// Write three ideas for a prompt. There is no AI marking, finishing is what counts.
@Observable @MainActor
final class CreativityGameViewModel {
    static let ideaCount = 3

    let difficulty: Difficulty
    private(set) var prompt: String = ""
    var ideas: [String] = Array(repeating: "", count: ideaCount)
    private(set) var secondsLeft: Int?
    private(set) var result: MiniGameResult?
    // Goes up on every restart so the view starts a new timer.
    private(set) var round = 0
    private let service: MiniGameServiceProtocol

    init(difficulty: Difficulty, service: MiniGameServiceProtocol? = nil) {
        self.difficulty = difficulty
        self.service = service ?? FirestoreMiniGameService()
        restart()
    }

    // Easy has no timer, harder levels give less time.
    static func timeLimit(for difficulty: Difficulty) -> Int? {
        switch difficulty {
        case .easy: nil
        case .medium: 120
        case .hard: 60
        }
    }

    // An idea needs at least two words so a single letter doesn't count.
    static func isValid(_ idea: String) -> Bool {
        idea.split(whereSeparator: \.isWhitespace).count >= 2
    }

    var validCount: Int { ideas.filter(Self.isValid).count }
    var canSubmit: Bool { validCount == Self.ideaCount }

    // Counts down once a second until time runs out or the game ends.
    func runTimer() async {
        while let left = secondsLeft, left > 0, result == nil {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, result == nil else { return }
            secondsLeft = left - 1
        }
        if secondsLeft == 0 && result == nil { await finish() }
    }

    func submit() async {
        guard canSubmit, result == nil else { return }
        await finish()
    }

    func restart() {
        prompt = CreativityPrompts.all.randomElement() ?? CreativityPrompts.all[0]
        ideas = Array(repeating: "", count: Self.ideaCount)
        secondsLeft = Self.timeLimit(for: difficulty)
        result = nil
        round += 1
    }

    private func finish() async {
        let done = validCount
        let finished = MiniGameResult(kind: .creativity, difficulty: difficulty,
                                      correct: done, total: Self.ideaCount,
                                      isPerfect: done == Self.ideaCount)
        result = finished
        await service.save(finished)
    }
}

enum CreativityPrompts {
    static let all = [
        "New uses for an empty plastic bottle",
        "Ways to make a school day more fun",
        "Inventions that would help people save water",
        "Names for a café run by robots",
        "Things you could do with a giant umbrella",
        "Ways to cut down on phone time",
        "Ideas for a game that teaches maths",
        "How a city could have fewer traffic jams"
    ]
}
