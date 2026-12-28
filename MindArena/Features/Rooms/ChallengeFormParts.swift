//
//  ChallengeFormParts.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 28/12/2026.
//

import SwiftUI

// Chooses the questions of a room or tournament: a random mix from a category,
// or one published quiz. Quizzes are shown per category so the list stays short.
struct QuestionPickerSection: View {
    @Binding var quiz: QuizSummary?
    let quizzes: [QuizSummary]

    private var usesQuiz: Bool { quiz?.isRandomMix == false }
    private var category: CategoryToken { quiz?.category ?? .reasoning }
    private var count: Int { quiz?.questionCount ?? 10 }

    // Only categories that have a quiz can be picked for a quiz.
    private var categories: [Category] {
        usesQuiz ? SeedData.categories.filter { category in quizzes.contains { $0.category == category.token } }
                 : SeedData.categories
    }

    private var source: Binding<Bool> {
        Binding(get: { usesQuiz }, set: { wantsQuiz in
            quiz = wantsQuiz ? (quizzes.first { $0.category == category } ?? quizzes.first) : .randomMix(category)
        })
    }

    private var pickedCategory: Binding<CategoryToken> {
        Binding(get: { category }, set: { token in
            quiz = usesQuiz ? quizzes.first { $0.category == token } : .randomMix(token, count: count)
        })
    }

    var body: some View {
        if !quizzes.isEmpty {
            Section("Questions") {
                OptionCards(options: [
                    .init(title: "Random mix", character: .dice, isSelected: !usesQuiz) { source.wrappedValue = false },
                    .init(title: "A quiz", character: .book, isSelected: usesQuiz) { source.wrappedValue = true }
                ])
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        }
        Section(quizzes.isEmpty ? "Questions" : "") {
            Picker("Category", selection: pickedCategory) {
                ForEach(categories) { Text($0.name).tag($0.token) }
            }
            if usesQuiz {
                Picker("Quiz", selection: $quiz) {
                    ForEach(quizzes.filter { $0.category == category }) { Text($0.title).tag(Optional($0)) }
                }
                if let quiz {
                    note("\(quiz.questionCount) questions · \(quiz.difficulty.title) · by \(quiz.creatorName)")
                }
            } else {
                Picker("Questions", selection: Binding(
                    get: { count }, set: { quiz = .randomMix(category, count: $0) }
                )) {
                    ForEach(QuizSummary.poolCounts, id: \.self) { Text("\($0)").tag($0) }
                }
                note("New questions every game.")
            }
        }
        .listRowBackground(Color.ma.bgSurface)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(MAFont.caption)
            .foregroundStyle(Color.ma.textMuted)
    }
}

// Whether the host answers the questions too, or only runs the game.
struct HostRoleSection: View {
    @Binding var hostPlays: Bool
    // The last choice is used for the next game.
    @AppStorage("host.plays") private var lastChoice = true

    var body: some View {
        Section("Your role") {
            OptionCards(options: [
                .init(title: "Play", character: .players, isSelected: hostPlays) { hostPlays = true },
                .init(title: "Monitor", isSelected: !hostPlays) { hostPlays = false }
            ])
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            Text(hostPlays ? "You play and earn XP."
                           : "You run the game and see the answers.")
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
        }
        .listRowBackground(Color.clear)
        .onAppear { hostPlays = lastChoice }
        .onChange(of: hostPlays) { _, plays in lastChoice = plays }
    }
}

#Preview("Setup parts · light") {
    @Previewable @State var quiz: QuizSummary? = .randomMix(.reasoning)
    @Previewable @State var plays = true
    Form {
        QuestionPickerSection(quiz: $quiz, quizzes: SeedData.quizzes)
        HostRoleSection(hostPlays: $plays)
    }
    .scrollContentBackground(.hidden)
    .maScreenBackground()
    .preferredColorScheme(.light)
}
