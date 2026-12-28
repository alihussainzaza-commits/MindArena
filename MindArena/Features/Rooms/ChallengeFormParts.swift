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
        Section("Questions") {
            if !quizzes.isEmpty {
                Picker("Questions", selection: source) {
                    Text("Random mix").tag(false)
                    Text("A quiz").tag(true)
                }
                .pickerStyle(.segmented)
            }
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
                Picker("Number of questions", selection: Binding(
                    get: { count }, set: { quiz = .randomMix(category, count: $0) }
                )) {
                    ForEach(QuizSummary.poolCounts, id: \.self) { Text("\($0)").tag($0) }
                }
                note("Different questions every game, from the category's pool.")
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
            Picker("Your role", selection: $hostPlays) {
                Text("Play").tag(true)
                Text("Monitor").tag(false)
            }
            .pickerStyle(.segmented)
            Text(hostPlays ? "You answer like everyone else and earn XP. You don't see the right answers."
                           : "You don't play. You see who has answered, and you can pause, skip and remove players.")
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
        }
        .listRowBackground(Color.ma.bgSurface)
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
