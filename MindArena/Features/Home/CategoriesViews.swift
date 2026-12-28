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
    // Started when the card was tapped, so the list is there sooner.
    var early: Task<[QuizSummary], Never>?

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
                ScreenHeader(title: category.name, subtitle: category.token.shortLine,
                             character: CharacterKind(category: category.token))

                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Text("Difficulty")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                    DifficultyPicker(selection: Binding(get: { level }, set: { picked = $0 }))
                    Text(levelNote)
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    if suggestsHard {
                        Label("Try Hard!", systemImage: "flame")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textLink)
                    }
                }

                VStack(spacing: MASpacing.md) {
                    NavigationLink(value: HomeRoute.quiz(mix, level)) {
                        CharacterCardFace(title: "Quick mix", line: "\(mix.questionCount) questions", button: "Play",
                                          kind: .dice, isWide: true)
                    }
                    if let game = MiniGameKind(category: category.token) {
                        NavigationLink(value: HomeRoute.miniGame(game, level)) {
                            CharacterCardFace(title: game.title, line: detail(of: game), button: "Play",
                                              kind: CharacterKind(category: category.token), isWide: true)
                        }
                    }
                    extraMode(.problemSolver, quiz: .marathon(category.token), icon: "figure.run")
                    extraMode(.deepThinker, quiz: .speedRound(category.token), icon: "bolt.fill")
                }
                .buttonStyle(.pressable)

                quizList
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.top, MASpacing.xs)
            .padding(.bottom, MASpacing.xl)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .screenTitle(category.name)
        .task {
            if let early, isLoading {
                quizzes = await early.value
            } else {
                quizzes = await model.quizzes(for: category.token)
            }
            isLoading = false
        }
    }

    // A way to play that a level unlocks.
    @ViewBuilder
    private func extraMode(_ reward: LevelReward, quiz: QuizSummary, icon: String) -> some View {
        if session?.currentUser?.has(reward) ?? false {
            let seconds = QuizPracticeViewModel.seconds(for: level, quizTime: quiz.timePerQuestion)
            NavigationLink(value: HomeRoute.quiz(quiz, level)) {
                ListRow(title: reward.unlockTitle, detail: "\(quiz.questionCount) questions · \(seconds)s",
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
                .buttonStyle(.pressable)
            }
        }
    }

    private var levelNote: String {
        let seconds = QuizPracticeViewModel.seconds(for: level, quizTime: mix.timePerQuestion)
        let note = "\(seconds)s · \(level.basePoints) points"
        return level == recommended && !suggestsHard ? note + " · Recommended" : note
    }

    // Shows what the level changes in this game.
    private func detail(of game: MiniGameKind) -> String {
        switch game {
        case .memory: return "\(MemoryBoard.pairs(for: level)) pairs"
        case .language: return "\(LanguageSentences.rounds(for: level)) sentences"
        case .creativity:
            let limit = CreativityGameViewModel.timeLimit(for: level)
            return limit.map { "3 ideas · \($0)s" } ?? "3 ideas · No timer"
        }
    }
}

// Easy, Medium and Hard as three cards with stars.
struct DifficultyPicker: View {
    @Binding var selection: Difficulty

    var body: some View {
        HStack(spacing: MASpacing.md) {
            ForEach(Array(Difficulty.allCases.enumerated()), id: \.element) { index, level in
                let isSelected = level == selection
                Button {
                    selection = level
                } label: {
                    VStack(spacing: MASpacing.sm) {
                        HStack(spacing: 3) {
                            ForEach(0..<3) { star in
                                Image(systemName: star <= index ? "star.fill" : "star")
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(isSelected ? Color.ma.textOnPrimary : Color.ma.gold)
                        Text(level.title)
                            .font(MAFont.section)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .foregroundStyle(isSelected ? Color.ma.textOnPrimary : Color.ma.textPrimary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 76)
                    .cardSurface(isSelected ? Color.ma.primary : Color.ma.bgSurface,
                                 edge: isSelected ? Color.ma.primaryEdge : Color.ma.edge)
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(level.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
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
