//
//  QuizOutcomeViews.swift
//  MindArena
//
//  Created by Hamza Rasheed on 04/12/2026.
//

import SwiftUI

// Loads one quiz by id for the preview, submitted and feedback screens.
@MainActor
@Observable
final class QuizLookup {
    private(set) var quiz: CreatorQuiz?

    func load(_ id: String) async {
        quiz = await FirestoreQuizService().quizzes().first { $0.id == id }
    }
}

// MARK: - Preview

// Shows the quiz the way a player would see it.
struct QuizPreviewView: View {
    let quizID: String
    @Environment(CreatorRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @State private var lookup = QuizLookup()
    @State private var index = 0
    @State private var submitFailed = false

    var body: some View {
        RoomScreen(navigationTitle: "Preview") {
            ScreenHeader(title: "Preview",
                         subtitle: lookup.quiz?.title)

            if let quiz = lookup.quiz, quiz.questions.indices.contains(index) {
                let question = quiz.questions[index]
                Text("Question \(index + 1) of \(quiz.questions.count)")
                    .font(MAFont.contextLabel)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.ma.textMuted)
                CardView {
                    VStack(alignment: .leading, spacing: MASpacing.sm) {
                        Text(question.text.isEmpty ? "(No question text yet)" : question.text)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Color.ma.textPrimary)
                        if let media = question.media {
                            QuestionMediaView(media: media, showsDetails: false)
                        }
                    }
                }
                VStack(spacing: MASpacing.sm) {
                    ForEach(question.options.indices, id: \.self) { option in
                        AnswerOptionButton(letter: LiveQuestion.letters[option],
                                           text: question.options[option].isEmpty ? "(empty)" : question.options[option],
                                           state: option == question.correctIndex ? .correct : .idle) {}
                            .disabled(true)
                    }
                }
                Text("Explanation: \(question.explanation.isEmpty ? "missing" : question.explanation)")
                    .font(MAFont.caption)
                    .foregroundStyle(question.explanation.isEmpty ? Color.ma.textWarning : Color.ma.textMuted)
                HStack {
                    SecondaryButton("Previous", icon: "chevron.left") { index = max(index - 1, 0) }
                    SecondaryButton("Next", icon: "chevron.right") { index = min(index + 1, quiz.questions.count - 1) }
                }
                VStack(spacing: MASpacing.sm) {
                    // Quizzes in review or published can only be looked at.
                    if quiz.status.canEdit {
                        PrimaryButton("Submit", icon: "paperplane", isEnabled: quiz.canSubmit) {
                            Task {
                                do {
                                    _ = try await FirestoreQuizService().submit(quiz)
                                    router.replaceTop(with: .submitted(quizID))
                                } catch {
                                    submitFailed = true
                                }
                            }
                        }
                        if submitFailed {
                            Label("Couldn't submit it. Check your connection.",
                                  systemImage: "exclamationmark.triangle")
                                .font(MAFont.caption)
                                .foregroundStyle(Color.ma.textError)
                        }
                    }
                    SecondaryButton("Back", icon: "pencil") { dismiss() }
                }
            }
        }
        .task { await lookup.load(quizID) }
    }
}

// MARK: - Submitted

struct QuizSubmittedView: View {
    let quizID: String
    @Environment(SessionStore.self) private var session
    @Environment(CreatorRouter.self) private var router
    @State private var lookup = QuizLookup()

    private var name: String { session.currentUser?.displayName ?? SeedData.quizCreator.displayName }

    var body: some View {
        RoomScreen(navigationTitle: "Submitted") {
            ScreenHeader(contextLabel: lookup.quiz?.title, title: "Submitted",
                         subtitle: "Submitted by \(name)")
            CardView(fill: Color.ma.bgSelected) {
                Label("Awaiting admin approval", systemImage: "hourglass")
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textPrimary)
            }
            InfoNote(text: "An admin will check it before anyone can play.",
                     icon: "checkmark.shield")
            VStack(spacing: MASpacing.sm) {
                PrimaryButton("My quizzes", icon: "list.clipboard") { router.backToMyQuizzes() }
                SecondaryButton("Back", icon: "chevron.left") { router.popToRoot() }
            }
        }
        .navigationBarBackButtonHidden()
        .task { await lookup.load(quizID) }
    }
}

// MARK: - Returned quiz

struct RejectedQuizFeedbackView: View {
    let quizID: String
    @Environment(CreatorRouter.self) private var router
    @State private var lookup = QuizLookup()

    var body: some View {
        RoomScreen(navigationTitle: "Feedback") {
            ScreenHeader(contextLabel: lookup.quiz?.title, title: "Fix this question")
            CardView {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Label("Returned", systemImage: "arrow.uturn.backward.circle.fill")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textWarning)
                    Text("Admin: Taylor Brooks")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    Text(lookup.quiz?.feedback ?? "")
                        .font(MAFont.body)
                        .foregroundStyle(Color.ma.textPrimary)
                }
            }
            .accessibilityElement(children: .combine)
            InfoNote(text: "Only fix this question.",
                     icon: "info.circle")
            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Edit question", icon: "pencil") { router.replaceTop(with: .editor(quizID)) }
                SecondaryButton("My quizzes", icon: "list.clipboard") { router.backToMyQuizzes() }
            }
        }
        .task { await lookup.load(quizID) }
    }
}

#Preview("Submitted · dark") {
    NavigationStack { QuizSubmittedView(quizID: "cq-word-masters") }
        .environment(CreatorRouter())
        .environment(SessionStore())
        .preferredColorScheme(.dark)
}

#Preview("Feedback · light") {
    NavigationStack { RejectedQuizFeedbackView(quizID: "cq-memory-match") }
        .environment(CreatorRouter())
        .preferredColorScheme(.light)
}
