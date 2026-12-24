//
//  DifficultyAndLevels.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// MARK: - Difficulty

// Lets the player choose Easy, Medium or Hard before starting a challenge.
struct ChallengeDifficultyView: View {
    let category: Category
    let quiz: QuizSummary
    @Environment(SessionStore.self) private var session
    @State private var selected: Difficulty = .medium

    // Suggests an easier level for younger and older age ranges. This only
    // changes the suggestion, not the scoring.
    private var recommended: Difficulty {
        switch session.currentUser?.prefs.ageRange ?? .a18to24 {
        case .a14to17: .easy
        case .a64plus: .easy
        default: .medium
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(contextLabel: "Category · \(category.name)",
                             title: "Choose a difficulty",
                             subtitle: miniGame == nil ? "\(quiz.title) · \(quiz.questionCount) questions"
                                                       : "Practice mini-game · \(XPEngine.miniGameComplete)–\(XPEngine.miniGamePerfect) XP")

                VStack(spacing: MASpacing.sm) {
                    ForEach(Difficulty.allCases) { difficulty in
                        RadioCard(title: difficulty.title,
                                  subtitle: subtitle(for: difficulty),
                                  icon: icon(for: difficulty),
                                  isSelected: selected == difficulty) {
                            selected = difficulty
                        }
                    }
                }

                Label("Recommended for you: \(recommended.title). This only affects practice suggestions, never competition scoring.",
                      systemImage: "sparkles")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)

                NavigationLink(value: startRoute) {
                    Text("Start challenge")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: MASize.buttonLarge)
                        .foregroundStyle(Color.ma.textOnPrimary)
                        .background(Color.ma.primary)
                        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Difficulty")
        .navigationBarTitleDisplayMode(.inline)
    }

    // Memory, Language and Creativity open their mini-game, the others play the quiz.
    private var miniGame: MiniGameKind? { MiniGameKind(category: category.token) }

    private var startRoute: HomeRoute {
        if let miniGame { return .miniGame(miniGame, selected) }
        return .quiz(quiz, selected)
    }

    // Shows what the difficulty changes in this game.
    private func subtitle(for difficulty: Difficulty) -> String {
        switch miniGame {
        case .memory: "\(difficulty.blurb) · \(MemoryBoard.pairs(for: difficulty)) pairs"
        case .language: "\(difficulty.blurb) · \(LanguageSentences.rounds(for: difficulty)) sentences"
        case .creativity:
            if let limit = CreativityGameViewModel.timeLimit(for: difficulty) {
                "\(difficulty.blurb) · \(limit)s for 3 ideas"
            } else {
                "\(difficulty.blurb) · no timer"
            }
        case nil:
            if quiz.timePerQuestion > 0 {
                "\(difficulty.blurb) · \(QuizPracticeViewModel.seconds(for: difficulty, quizTime: quiz.timePerQuestion))s each · \(difficulty.basePoints) points"
            } else {
                "\(difficulty.blurb) · \(difficulty.basePoints) points"
            }
        }
    }

    private func icon(for difficulty: Difficulty) -> String {
        switch difficulty {
        case .easy: "leaf"
        case .medium: "flame"
        case .hard: "bolt"
        }
    }
}

// MARK: - Levels & XP

// Explains how XP works and shows the full level table.
struct LevelsInfoView: View {
    @Environment(SessionStore.self) private var session

    private var totalXP: Int { session.currentUser?.totalXP ?? 0 }
    private var currentLevel: Int { LevelSystem.level(for: totalXP) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(contextLabel: "Player",
                             title: "Levels & XP",
                             subtitle: "Earn XP as you play to rise through the levels.")

                CardView {
                    VStack(alignment: .leading, spacing: MASpacing.sm) {
                        Text("You're here")
                            .font(MAFont.contextLabel)
                            .foregroundStyle(Color.ma.textMuted)
                        Text(LevelSystem.summaryLine(forTotalXP: totalXP))
                            .font(MAFont.rowTitle)
                            .foregroundStyle(Color.ma.textPrimary)
                        ProgressBarView(value: LevelSystem.progressInLevel(fromTotalXP: totalXP))
                    }
                }

                groupCard("How you earn XP") {
                    bullet("Multiplayer match", "\(XPEngine.perCorrectMultiplayer) XP per correct answer plus a placement bonus (\(placementText)).")
                    bullet("Bot practice", "\(XPEngine.perCorrectPractice) XP per correct answer plus \(XPEngine.practiceBase). Practice XP is kept separate from rankings.")
                    bullet("Mini-games", "\(XPEngine.miniGameComplete) XP for finishing, or \(XPEngine.miniGamePerfect) for a perfect run.")
                    bullet("Tournament champion", "A \(XPEngine.championBonus) XP bonus and the Campus Champion badge.")
                }

                groupCard("Levels") {
                    ForEach(Array(LevelSystem.thresholds.enumerated()), id: \.offset) { index, threshold in
                        let level = index + 1
                        LevelRow(level: level,
                                 title: LevelSystem.title(forLevel: level),
                                 xp: threshold,
                                 isCurrent: level == currentLevel)
                    }
                }

                groupCard("What levels unlock") {
                    bullet("Looks only", "Levels unlock titles and profile colours, never an advantage in a match.")
                    bullet("From Level 3", "Host a private friend challenge.")
                    bullet("From Level 5", "Hard difficulty is recommended for you.")
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Levels & XP")
        .navigationBarTitleDisplayMode(.inline)
    }

    // e.g. "1st 80 · 2nd 60 · 3rd 40 · 4th+ 20"
    private var placementText: String {
        let places = ["1st", "2nd", "3rd"]
        let top = zip(places, XPEngine.placementBonuses).map { "\($0) \($1)" }
        return (top + ["4th+ \(XPEngine.otherPlacementBonus)"]).joined(separator: " · ")
    }

    // A titled card with a list of points inside.
    @ViewBuilder
    private func groupCard<Content: View>(_ title: String, @ViewBuilder content: @escaping () -> Content) -> some View {
        VStack(alignment: .leading, spacing: MASpacing.sm) {
            Text(title)
                .font(MAFont.section)
                .foregroundStyle(Color.ma.textPrimary)
            CardView {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    content()
                }
            }
        }
    }

    // One point with a title and a short explanation.
    private func bullet(_ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: MASpacing.sm) {
            Image(systemName: "bolt.fill")
                .font(.caption)
                .foregroundStyle(Color.ma.highlight)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Text(detail)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
        }
    }
}

// One line of the level table.
struct LevelRow: View {
    let level: Int
    let title: String
    let xp: Int
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: MASpacing.md) {
            Text("L\(level)")
                .font(MAFont.rowTitle)
                .monospacedDigit()
                .foregroundStyle(isCurrent ? Color.ma.textOnPrimary : Color.ma.textPrimary)
                .frame(width: 40, height: 32)
                .background(isCurrent ? Color.ma.primary : Color.ma.bgSelected)
                .clipShape(RoundedRectangle(cornerRadius: MARadius.sm, style: .continuous))
            Text(title)
                .font(MAFont.body)
                .foregroundStyle(Color.ma.textPrimary)
            Spacer()
            Text("\(xp.formatted()) XP")
                .font(MAFont.caption)
                .monospacedDigit()
                .foregroundStyle(Color.ma.textMuted)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Level \(level), \(title), \(xp) XP\(isCurrent ? ", current level" : "")")
    }
}

#Preview("Difficulty") {
    NavigationStack {
        ChallengeDifficultyView(category: SeedData.categories[0], quiz: SeedData.quizzes[0])
            .environment(SessionStore())
    }
}

#Preview("Levels & XP") {
    NavigationStack {
        LevelsInfoView()
            .environment({
                let store = SessionStore()
                store.debugSignIn(as: SeedData.player)
                return store
            }())
    }
}
