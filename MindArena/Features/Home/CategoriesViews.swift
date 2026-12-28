//
//  CategoriesViews.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Everything to play in one category. The difficulty is picked at the top,
// then one tap starts a random mix, the mini-game or a quiz.
struct CategoryQuizzesView: View {
    let category: Category

    @Environment(SessionStore.self) private var session: SessionStore?
    @State private var model = CatalogViewModel()
    @State private var quizzes: [QuizSummary] = []
    @State private var isLoading = true
    @State private var picked: Difficulty?

    // Suggests an easier level for younger and older age ranges. This only
    // changes the suggestion, not the scoring.
    private var recommended: Difficulty {
        switch session?.currentUser?.prefs.ageRange ?? .a18to24 {
        case .a14to17, .a64plus: .easy
        default: .medium
        }
    }

    // Experienced players are advised to try Hard. Nothing is locked here.
    private var suggestsHard: Bool {
        (session?.currentUser?.level ?? 1) >= 5 && level != .hard
    }

    private var level: Difficulty { picked ?? recommended }
    private var mix: QuizSummary { .randomMix(category.token) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.xl) {
                ScreenHeader(contextLabel: "Practice · \(category.name)",
                             title: category.name,
                             subtitle: category.detail)

                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Text("Difficulty")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                    SegmentedTabs(options: Difficulty.allCases, titleFor: \.title,
                                  selection: Binding(get: { level }, set: { picked = $0 }))
                    Text(levelNote)
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    if suggestsHard {
                        Label("You're level \(session?.currentUser?.level ?? 5). Try Hard for a bigger challenge.", systemImage: "flame")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textLink)
                    }
                }

                VStack(spacing: MASpacing.sm) {
                    NavigationLink(value: HomeRoute.quiz(mix, level)) {
                        ListRow(title: "Quick mix", detail: "\(mix.questionCount) random questions, new ones each time",
                                icon: "shuffle", tint: category.color, trailing: "Play")
                    }
                    if let game = MiniGameKind(category: category.token) {
                        NavigationLink(value: HomeRoute.miniGame(game, level)) {
                            ListRow(title: game.title, detail: detail(of: game),
                                    icon: category.icon, tint: category.color, trailing: "Play")
                        }
                    }
                    extraMode(.problemSolver, quiz: .marathon(category.token), icon: "figure.run")
                    extraMode(.deepThinker, quiz: .speedRound(category.token), icon: "bolt.fill")
                }
                .buttonStyle(.plain)

                quizList
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            quizzes = await model.quizzes(for: category.token)
            isLoading = false
        }
    }

    // A way to play that a level unlocks.
    @ViewBuilder
    private func extraMode(_ reward: LevelReward, quiz: QuizSummary, icon: String) -> some View {
        if session?.currentUser?.has(reward) ?? false {
            let seconds = QuizPracticeViewModel.seconds(for: level, quizTime: quiz.timePerQuestion)
            NavigationLink(value: HomeRoute.quiz(quiz, level)) {
                ListRow(title: reward.unlockTitle, detail: "\(quiz.questionCount) random questions, \(seconds)s each",
                        icon: icon, tint: category.color, trailing: "Play")
            }
        } else {
            LockedRow(reward: reward)
        }
    }

    @ViewBuilder
    private var quizList: some View {
        if isLoading {
            ProgressView("Loading quizzes…").frame(maxWidth: .infinity)
        } else if !quizzes.isEmpty {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                Text("Quizzes")
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textPrimary)
                VStack(spacing: MASpacing.sm) {
                    ForEach(quizzes) { quiz in
                        NavigationLink(value: HomeRoute.quiz(quiz, level)) {
                            ListRow(title: quiz.title, detail: "\(quiz.questionCount) questions · by \(quiz.creatorName)",
                                    icon: "list.bullet.rectangle", tint: category.color, trailing: "Play")
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var levelNote: String {
        let seconds = QuizPracticeViewModel.seconds(for: level, quizTime: mix.timePerQuestion)
        let note = "\(level.blurb) · \(seconds)s and \(level.basePoints) points per question"
        return level == recommended && !suggestsHard ? note + " · recommended for you" : note
    }

    // Shows what the level changes in this game.
    private func detail(of game: MiniGameKind) -> String {
        switch game {
        case .memory: return "Mini-game · \(MemoryBoard.pairs(for: level)) pairs"
        case .language: return "Mini-game · \(LanguageSentences.rounds(for: level)) sentences"
        case .creativity:
            let limit = CreativityGameViewModel.timeLimit(for: level)
            return "Mini-game · " + (limit.map { "\($0)s for 3 ideas" } ?? "no timer")
        }
    }
}

#Preview("Category · light") {
    NavigationStack { CategoryQuizzesView(category: SeedData.categories[0]) }
        .preferredColorScheme(.light)
}

#Preview("Category with a mini-game · dark") {
    NavigationStack { CategoryQuizzesView(category: SeedData.categories[1]) }
        .preferredColorScheme(.dark)
}
