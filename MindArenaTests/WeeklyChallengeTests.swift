//
//  WeeklyChallengeTests.swift
//  MindArenaTests
//
//  Created by Yousif Husain Kadhem on 31/12/2026.
//

import Foundation
import Testing
@testable import MindArena

struct WeeklyChallengeTests {
    private let calendar = Calendar(identifier: .iso8601)

    // The week ids of the next few years, one after another.
    private func weeks(_ count: Int, from start: Date = .now) -> [String] {
        (0..<count).compactMap { calendar.date(byAdding: .weekOfYear, value: $0, to: start)?.weekID }
    }

    private func game(_ mode: HistoryMode = .bot, _ category: CategoryToken = .reasoning,
                      placement: String = "Practice", correct: Int = 8, total: Int = 10, xp: Int = 50,
                      date: Date = .now, players: [String] = []) -> HistoryEntry {
        HistoryEntry(id: UUID().uuidString, title: "Game", mode: mode, category: category,
                     placement: placement, points: 0, correct: correct, total: total, xp: xp,
                     date: date, playerIDs: players)
    }

    private func rule(_ kind: WeeklyChallengeKind, _ target: Int) -> WeeklyChallenges.Rule {
        WeeklyChallenges.Rule(kind: kind, target: target, level: 0)
    }

    // MARK: Picking

    @Test func fourDifferentChallengesEveryWeek() {
        for week in weeks(260) {
            let challenges = WeeklyChallenges.challenges(weekID: week, history: [])
            #expect(challenges.count == WeeklyChallenges.perWeek)
            #expect(Set(challenges.map(\.kind)).count == WeeklyChallenges.perWeek, "\(week)")
            #expect(Set(challenges.map(\.id)).count == WeeklyChallenges.perWeek)
            // One that needs other players, three that can be done alone.
            #expect(challenges.filter(\.kind.isRanked).count == 1)
        }
    }

    @Test func sameChallengesForTheWholeWeek() {
        let week = Date.now.weekID
        #expect(WeeklyChallenges.rules(weekID: week) == WeeklyChallenges.rules(weekID: week))
    }

    @Test func noTypeComesTwoWeeksInARow() {
        let all = weeks(400).map { Set(WeeklyChallenges.rules(weekID: $0).map(\.kind)) }
        for (this, next) in zip(all, all.dropFirst()) {
            #expect(this.isDisjoint(with: next))
        }
    }

    @Test func everyTypeComesOnceInACycle() {
        // Starts on the first week of a cycle.
        let index = WeeklyChallenges.weekIndex(Date.now.weekID)
        let offset = index % WeeklyChallenges.cycleLength
        guard let start = calendar.date(byAdding: .weekOfYear, value: -offset, to: .now) else { return }
        let kinds = weeks(WeeklyChallenges.cycleLength, from: start)
            .flatMap { WeeklyChallenges.rules(weekID: $0).map(\.kind) }
        #expect(kinds.count == WeeklyChallengeKind.allCases.count)
        #expect(Set(kinds) == Set(WeeklyChallengeKind.allCases))
    }

    @Test func categoriesAreNotRepeatedInAWeek() {
        for week in weeks(200) {
            let categories = WeeklyChallenges.rules(weekID: week)
                .flatMap { [$0.category, $0.secondCategory].compactMap { $0 } }
            #expect(Set(categories).count == categories.count)
        }
    }

    @Test func thePoolIsBig() {
        #expect(WeeklyChallengeKind.allCases.count >= 32)
        #expect(WeeklyChallenges.poolSize >= 150)
        let titles = Set(weeks(520).flatMap { WeeklyChallenges.challenges(weekID: $0, history: []).map(\.title) })
        #expect(titles.count >= 120)
    }

    @Test func weekIndexCountsWeeks() {
        #expect(WeeklyChallenges.weekIndex("2024-W01") == 0)
        #expect(WeeklyChallenges.weekIndex("2024-W02") == 1)
        // 2026 has 53 weeks.
        #expect(WeeklyChallenges.weekIndex("2027-W01") == WeeklyChallenges.weekIndex("2026-W53") + 1)
        #expect(WeeklyChallenges.weekIndex("2023-W52") == -1)
    }

    @Test func rewardsGrowWithTheTarget() {
        #expect(rule(.playGames, 12).rewardXP == 100)
        #expect(WeeklyChallenges.Rule(kind: .playGames, target: 18, level: 2).rewardXP == 200)
        // Every reward fits in one save under the Firestore rules.
        for week in weeks(100) {
            for challenge in WeeklyChallenges.challenges(weekID: week, history: []) {
                #expect(challenge.rewardXP <= 600)
            }
        }
    }

    // MARK: Progress

    @Test func onlyThisWeekCounts() {
        let week = Date.now.weekID
        let old = Date.now.addingTimeInterval(-14 * 24 * 3600)
        let history = CategoryToken.allCases.map { game(.multiplayer, $0, placement: "1st of 4", date: old) }
        for challenge in WeeklyChallenges.challenges(weekID: week, history: history) {
            #expect(challenge.progress == 0, "\(challenge.title)")
        }
    }

    @Test func countsGamesAnswersAndXP() {
        let week = [game(correct: 7), game(.memory, .memory, correct: 3, total: 3), game(.creativity, .creativity, correct: 3, total: 3)]
        #expect(WeeklyChallenges.progress(for: rule(.playGames, 12), in: week) == 3)
        // Idea Sprint has no right answers.
        #expect(WeeklyChallenges.progress(for: rule(.correctAnswers, 120), in: week) == 10)
        #expect(WeeklyChallenges.progress(for: rule(.perfectGames, 2), in: week) == 1)
        #expect(WeeklyChallenges.progress(for: rule(.miniGames, 5), in: week) == 2)
        #expect(WeeklyChallenges.progress(for: rule(.atlasGames, 5), in: week) == 1)
        #expect(WeeklyChallenges.progress(for: rule(.earnXP, 600), in: week) == 150)
    }

    @Test func everyCategoryNeedsEachOne() {
        let week = (0..<6).map { _ in game(.bot, .reasoning) } + [game(.bot, .memory)]
        #expect(WeeklyChallenges.progress(for: rule(.everyCategory, 2), in: week) == 3)
        let all = CategoryToken.allCases.map { game(.bot, $0) }
        #expect(WeeklyChallenges.progress(for: rule(.everyCategory, 1), in: all) == 5)
    }

    @Test func twoCategoriesNeedsBoth() {
        var both = rule(.twoCategories, 6)
        both.category = .memory
        both.secondCategory = .language
        let onlyMemory = (0..<6).map { _ in game(.bot, .memory) }
        #expect(WeeklyChallenges.progress(for: both, in: onlyMemory) == 3)
        let mixed = onlyMemory + (0..<3).map { _ in game(.bot, .language) }
        #expect(WeeklyChallenges.progress(for: both, in: mixed) == 6)
    }

    @Test func daysAndStreaks() {
        var utc = Calendar(identifier: .iso8601)
        utc.timeZone = .gmt
        let monday = utc.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        func day(_ n: Int) -> Date { monday.addingTimeInterval(Double(n) * 86_400 + 3600 * 10) }
        let week = [game(date: day(0)), game(date: day(0)), game(date: day(0)),
                    game(date: day(1)), game(date: day(3)), game(date: day(4)), game(date: day(5))]
        #expect(WeeklyChallenges.progress(for: rule(.activeDays, 4), in: week, calendar: utc) == 5)
        #expect(WeeklyChallenges.progress(for: rule(.dayStreak, 3), in: week, calendar: utc) == 3)
        #expect(WeeklyChallenges.progress(for: rule(.busyDays, 2), in: week, calendar: utc) == 1)
        #expect(WeeklyChallenges.progress(for: rule(.bestDay, 40), in: week, calendar: utc) == 24)
        // Day 5 is Saturday.
        #expect(WeeklyChallenges.progress(for: rule(.weekend, 4), in: week, calendar: utc) == 1)
    }

    @Test func rankedChallengesIgnorePractice() {
        let week = [game(.multiplayer, placement: "1st of 4", players: ["a", "b", "c"]),
                    game(.tournament, .memory, placement: "3rd of 4", correct: 5, players: ["a", "d"]),
                    game(.multiplayer, placement: "No points", correct: 0, players: ["e"]),
                    game(.bot)]
        #expect(WeeklyChallenges.progress(for: rule(.rankedGames, 5), in: week) == 3)
        #expect(WeeklyChallenges.progress(for: rule(.rankedWins, 2), in: week) == 1)
        #expect(WeeklyChallenges.progress(for: rule(.podiums, 3), in: week) == 2)
        #expect(WeeklyChallenges.progress(for: rule(.rankedCorrect, 40), in: week) == 13)
        #expect(WeeklyChallenges.progress(for: rule(.opponents, 6), in: week) == 5)
        #expect(WeeklyChallenges.progress(for: rule(.rankedCategories, 2), in: week) == 2)
    }

    @Test func progressStopsAtTheTarget() {
        let week = (0..<30).map { _ in game() }
        let challenges = WeeklyChallenges.challenges(weekID: Date.now.weekID, history: week)
        for challenge in challenges { #expect(challenge.progress <= challenge.target) }
    }

    // MARK: Rewards

    @Test func claimedChallengesResetEachWeek() {
        let saved: [String: Any] = ["challengeWeek": "2026-W52", "challengesClaimed": ["2026-W52.playGames"]]
        #expect(GameRecorder.claimedChallenges(saved: saved, week: "2026-W52") == ["2026-W52.playGames"])
        #expect(GameRecorder.claimedChallenges(saved: saved, week: "2026-W53").isEmpty)
        #expect(GameRecorder.claimedChallenges(saved: [:], week: "2026-W53").isEmpty)
    }
}
