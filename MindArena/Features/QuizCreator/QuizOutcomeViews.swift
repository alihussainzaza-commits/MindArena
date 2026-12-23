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
            ScreenHeader(contextLabel: "Quiz Creator · Player preview", title: "See it as a player",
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
                        PrimaryButton("Submit quiz for review", icon: "paperplane", isEnabled: quiz.canSubmit) {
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
                            Label("The quiz couldn't be submitted. Check your connection and try again.",
                                  systemImage: "exclamationmark.triangle")
                                .font(MAFont.caption)
                                .foregroundStyle(Color.ma.textError)
                        }
                    }
                    SecondaryButton("Back to editing", icon: "pencil") { dismiss() }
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
            ScreenHeader(contextLabel: "Quiz Creator · \(lookup.quiz?.title ?? "Quiz")",
                         title: "Ready for a second look",
                         subtitle: "Submitted by \(name)")
            CardView(fill: Color.ma.bgSelected) {
                Label("Awaiting admin approval", systemImage: "hourglass")
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textPrimary)
            }
            InfoNote(text: "A creator checks every AI draft first. An admin then verifies the question, answer and attached media. Only approved quizzes can be published.",
                     icon: "checkmark.shield")
            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Track in my quizzes", icon: "list.clipboard") { router.backToMyQuizzes() }
                SecondaryButton("Back to creator workspace", icon: "chevron.left") { router.popToRoot() }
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
            ScreenHeader(contextLabel: "Quiz Creator · \(lookup.quiz?.title ?? "Quiz")",
                         title: "A small change to make")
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
            InfoNote(text: "Only the returned question needs revision. Previously approved questions keep their status. The quiz is not published until it is approved.",
                     icon: "info.circle")
            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Edit returned question", icon: "pencil") { router.replaceTop(with: .editor(quizID)) }
                SecondaryButton("View all quiz statuses", icon: "list.clipboard") { router.backToMyQuizzes() }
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
