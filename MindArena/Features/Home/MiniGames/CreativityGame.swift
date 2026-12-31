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
        "How a city could have fewer traffic jams",
        "New uses for an old sock",
        "Ways to make homework more fun",
        "Inventions for a house on the Moon",
        "Names for a new flavour of ice cream",
        "Ways to help a new student make friends",
        "Things you could do with a giant cardboard box",
        "Ideas for a holiday no one has had before",
        "Ways to keep a classroom cool in summer",
        "New sports you could play in a swimming pool",
        "Gadgets that would make mornings easier",
        "Ways to reuse old newspapers",
        "Ideas for a museum about the future",
        "Things a robot pet could do",
        "Ways to make a long car trip fun",
        "Names for a band of talking animals",
        "Ways to reduce food waste at home",
        "Ideas for a school club nobody has started yet",
        "Things you could build with 100 straws",
        "Ways to make a park better for everyone",
        "New features for a smart backpack",
        "Ideas for a game you can play without a screen",
        "Ways to celebrate a friend's birthday on a small budget",
        "Inventions that could help older people at home",
        "New uses for a broken umbrella",
        "Ways to make recycling more popular",
        "Ideas for a festival in your town",
        "Things you would pack for a trip to the desert",
        "Ways to help animals in hot weather",
        "Titles for a mystery story set at school",
        "Ideas for a café that only sells breakfast",
        "Ways to learn a new language faster",
        "Things a flying car would need",
        "New uses for empty glass jars",
        "Ways to make a rainy day exciting",
        "Ideas for a superhero with a useless power",
        "Ways to save electricity at school",
        "Inventions for people who always lose their keys",
        "Names for a planet you just discovered",
        "Ways to make a library more popular",
        "Ideas for a mural on your school wall",
        "Things you could teach a parrot to say",
        "Ways to make a city greener",
        "Ideas for a board game about space"
    ]
}
