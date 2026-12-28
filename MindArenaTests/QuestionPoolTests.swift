//
//  QuestionPoolTests.swift
//  MindArenaTests
//
//  Created by Abdullah Abuhassira on 28/12/2026.
//

import Foundation
import SwiftUI
import Testing
import UIKit
@testable import MindArena

struct QuestionPoolTests {
    private let categories = SeedData.categories.map(\.token)

    private func draw(_ count: Int, from pool: [LiveQuestion], seen: [String] = []) -> [LiveQuestion] {
        var generator = SystemRandomNumberGenerator()
        return QuestionPool.draw(count, from: pool, seen: seen, using: &generator)
    }

    @Test func everyBankQuestionIsComplete() {
        for category in categories {
            let questions = QuestionBank.questions(in: category)
            #expect(questions.count >= 30)
            #expect(Set(questions.map(\.id)).count == questions.count)
            #expect(QuestionPool.unique(questions).count == questions.count)
            for question in questions {
                #expect(Set(question.options).count == 4, "\(question.text)")
                #expect(!question.explanation.isEmpty)
            }
            // Every level is there, so the bot and the level picker have questions.
            for level in Difficulty.allCases { #expect(questions.filter { $0.difficulty == level }.count >= 6) }
        }
    }

    @Test func gameHasNoRepeats() {
        for category in categories {
            let game = draw(20, from: QuestionBank.questions(in: category))
            #expect(game.count == 20)
            #expect(Set(game.map(\.id)).count == 20)
        }
    }

    @Test func nextGamesHaveNewQuestions() {
        let pool = QuestionBank.questions(in: .reasoning)
        var seen: [String] = []
        for _ in 0..<3 {
            let game = draw(10, from: pool, seen: seen).map(\.id)
            #expect(Set(game).isDisjoint(with: seen))
            seen += game
        }
    }

    @Test func oldestQuestionsComeBackFirst() {
        let pool = Array(QuestionBank.questions(in: .general).prefix(6))
        let seen = pool.map(\.id)
        #expect(Set(draw(2, from: pool, seen: seen).map(\.id)) == Set(seen.prefix(2)))
    }

    @Test func mixingTheAnswersKeepsTheRightOne() {
        let original = QuestionBank.questions(in: .general)[1]
        var places: Set<Int> = []
        for _ in 0..<60 {
            let mixed = draw(1, from: [original])[0]
            #expect(mixed.options[mixed.correctIndex] == original.options[0])
            places.insert(mixed.correctIndex)
        }
        #expect(places.count == 4)
    }

    @Test func historyKeepsTheNewestOnce() {
        let defaults = UserDefaults(suiteName: "QuestionPoolTests-\(UUID().uuidString)")!
        let history = QuestionHistory(uid: "a", defaults: defaults)
        history.add(["1", "2", "3"])
        history.add(["1"])
        #expect(history.seen == ["2", "3", "1"])
        #expect(QuestionHistory(uid: "b", defaults: defaults).seen.isEmpty)
    }

    @Test func savedQuestionsLoadTheSame() {
        let game = draw(5, from: QuestionBank.questions(in: .language))
        let loaded = QuestionPoolService.decode(QuestionPoolService.encode(game), category: .language)
        #expect(loaded == game)
    }

    @Test func randomMixIsNotAQuiz() {
        #expect(QuizSummary.randomMix(.memory).isRandomMix)
        #expect(!SeedData.quizzes[0].isRandomMix)
    }
}

@MainActor
struct SetupTests {
    @Test func tournamentTimeIsAtLeastHalfAnHourAway() {
        for minute in stride(from: 0.0, to: 60, by: 7) {
            let now = Date(timeIntervalSinceReferenceDate: 800_000_000 + minute * 60)
            let start = TournamentSettings.nextHalfHour(after: now)
            #expect(start.timeIntervalSince(now) >= 1800)
            #expect(start.timeIntervalSince(now) <= 3600)
            #expect(start.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1800) == 0)
        }
    }

    @Test func sixLettersOrNumbersAreACode() {
        let model = RoomBrowserViewModel(service: MockRoomService())
        model.searchText = " mind42 "
        #expect(model.typedCode == "MIND42")
        model.searchText = "Mind Sprint"
        #expect(model.typedCode == nil)
    }

    @Test func playingHostTakesASeat() async {
        var room = SeedData.rooms[0]
        room.players = []
        room.hostId = "host"
        room.hostPlays = true
        let model = HostLobbyViewModel(room: room, service: MockRoomService())
        let watching = Task { await model.watchPlayers() }
        for _ in 0..<50 where model.room.players.isEmpty { try? await Task.sleep(for: .milliseconds(10)) }
        watching.cancel()
        #expect(model.room.players.first?.id == "host")
        #expect(model.room.players.first?.isReady == true)
        // One player is still not a match.
        #expect(!model.canStart)
    }

    @Test func onlyTheHostSkipsTheHostChecks() {
        var room = SeedData.rooms[0]
        room.hostId = "host"
        #expect(RoomMatchLink(room: room, playerID: "host").isHost)
        #expect(!RoomMatchLink(room: room, playerID: "alex").isHost)
    }

    @Test func testNamesAreFound() {
        #expect(DemoSeeder.isTest("Testquiz6"))
        #expect(DemoSeeder.isTest(" test "))
        #expect(!DemoSeeder.isTest("Logic Ladder"))
    }
}

// Every background has to keep the text readable.
@MainActor
struct BackgroundTests {
    private func luminance(_ color: UIColor) -> Double {
        var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        let parts = [r, g, b].map { value -> Double in
            let value = Double(value)
            return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]
    }

    private func contrast(_ a: Color, _ b: Color, _ traits: UITraitCollection) -> Double {
        let values = [a, b].map { luminance(UIColor($0).resolvedColor(with: traits)) }.sorted()
        return (values[1] + 0.05) / (values[0] + 0.05)
    }

    @Test(arguments: AppBackground.allCases, [UIUserInterfaceStyle.light, .dark])
    func textIsReadable(background: AppBackground, style: UIUserInterfaceStyle) {
        let traits = UITraitCollection {
            $0.userInterfaceStyle = style
            $0[AppBackgroundTrait.self] = background.rawValue
        }
        let palette = Color.ma
        for back in [palette.bgBase, palette.bgSurface, palette.bgHighlight, palette.bgSelected] {
            for text in [palette.textPrimary, palette.textMuted, palette.textLink, palette.textWarning, palette.textError, palette.textCorrect] {
                #expect(contrast(text, back, traits) >= 4.5)
            }
        }
        // The level header is always dark, so it has its own text colour.
        #expect(contrast(palette.textOnHeader, palette.levelHeader, traits) >= 4.5)
        // Chosen, right, wrong and time's up.
        for tint in [palette.primaryTint, palette.correctTint, palette.wrongTint, palette.warningTint] {
            #expect(contrast(palette.textPrimary, tint, traits) >= 4.5)
        }
        #expect(contrast(palette.textCorrect, palette.correctTint, traits) >= 4.5)
        for tier in BadgeTier.allCases {
            #expect(contrast(palette.textOnPrimary, tier.color, traits) >= 4.5)
            #expect(contrast(palette.textPrimary, tier.tint, traits) >= 4.5)
            #expect(contrast(palette.textMuted, tier.tint, traits) >= 4.5)
        }
        #expect(contrast(palette.textError, palette.wrongTint, traits) >= 4.5)
        #expect(contrast(palette.textWarning, palette.warningTint, traits) >= 4.5)
        // Dark text on every bright colour.
        for fill in [palette.primary, palette.accent, palette.correct, palette.wrong, palette.reasoning,
                     palette.memory, palette.creativity, palette.language, palette.general] {
            #expect(contrast(palette.textOnPrimary, fill, traits) >= 4.5)
        }
        // Colours used as text on cards.
        for text in [palette.textAccent] + CategoryToken.allCases.map(\.textColor) {
            #expect(contrast(text, palette.bgSurface, traits) >= 4.5)
        }
    }

    // The solid edge has to stand out from the card and the page.
    @Test(arguments: AppBackground.allCases)
    func edgesAreDarkerThanTheCard(background: AppBackground) {
        for shades in [background.light, background.dark] {
            #expect(shades.edge != shades.surface && shades.edge != shades.base)
        }
    }
}
