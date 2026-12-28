//
//  MyQuizzesView.swift
//  MindArena
//
//  Created by Hamza Rasheed on 04/12/2026.
//

import SwiftUI

struct MyQuizzesView: View {
    @Environment(CreatorRouter.self) private var router
    @State private var model = MyQuizzesViewModel()
    @State private var quizToDelete: CreatorQuiz?

    private let service: QuizServiceProtocol = FirestoreQuizService()

    var body: some View {
        RoomScreen(navigationTitle: "My quizzes") {
            ScreenHeader(contextLabel: "Quiz Creator · Library", title: "Every idea starts here")

            PrimaryButton("Create a custom quiz", icon: "plus") {
                router.push(.newQuiz(UUID().uuidString))
            }

            if model.quizzes.isEmpty {
                EmptyStateView(icon: "list.clipboard", title: "No quizzes yet",
                               message: "Create your first quiz to see it here.")
            } else {
                VStack(spacing: MASpacing.sm) {
                    ForEach(model.quizzes) { quiz in
                        VStack(alignment: .leading, spacing: MASpacing.xs) {
                            Button {
                                open(quiz)
                            } label: {
                                QuizRowCard(quiz: quiz)
                            }
                            .buttonStyle(.pressable)
                            if quiz.status == .returned {
                                Text(quiz.feedback.isEmpty ? "Returned for changes" : quiz.feedback)
                                    .font(MAFont.caption)
                                    .foregroundStyle(Color.ma.textWarning)
                                    .padding(.horizontal, MASpacing.xs)
                            }
                            if quiz.status == .draft || quiz.status == .returned {
                                TextLink("Delete a draft") { quizToDelete = quiz }
                                    .frame(minHeight: MASize.hitTarget, alignment: .leading)
                            }
                        }
                    }
                }
            }

            InfoNote(text: "Drafts and returned quizzes can be edited. Quizzes in review or published are read-only so hosts always play the approved version.",
                     icon: "info.circle")
        }
        .onAppear { Task { await model.load() } }
        .sheet(item: $quizToDelete) { quiz in
            DeleteQuizSheet(quiz: quiz) {
                Task {
                    await service.delete(quiz.id)
                    await model.load()
                    router.push(.deleted)
                }
            }
        }
    }

    // Returned quizzes open the feedback first; others open the editor.
    private func open(_ quiz: CreatorQuiz) {
        router.push(quiz.status == .returned ? .feedback(quiz.id) : .editor(quiz.id))
    }
}

// Confirmation before a draft is deleted for good.
struct DeleteQuizSheet: View {
    let quiz: CreatorQuiz
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            RoomScreen(navigationTitle: "Delete") {
                ScreenHeader(contextLabel: "Quiz Creator · \(quiz.title.isEmpty ? "Untitled" : quiz.title)",
                             title: "Delete this draft?",
                             subtitle: "\(quiz.questionCount) draft questions")
                InfoNote(text: "Deleting is permanent. Published quizzes used by events are archived instead, preserving results.",
                         icon: "exclamationmark.triangle", tint: Color.ma.textWarning)
                VStack(spacing: MASpacing.sm) {
                    DestructiveButton(title: "Delete draft", icon: "trash") {
                        dismiss()
                        onConfirm()
                    }
                    SecondaryButton("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct QuizDeletedView: View {
    @Environment(CreatorRouter.self) private var router

    var body: some View {
        RoomScreen(navigationTitle: "Deleted") {
            ScreenHeader(contextLabel: "Quiz Creator · Library", title: "Draft deleted")
            InfoNote(text: "The draft was removed. Your published quizzes and event submissions are unchanged.",
                     icon: "checkmark.circle")
            PrimaryButton("Back to my quizzes", icon: "chevron.left") { router.backToMyQuizzes() }
        }
        .navigationBarBackButtonHidden()
    }
}

#Preview("My quizzes · dark") {
    NavigationStack { MyQuizzesView().creatorDestinations() }
        .environment(CreatorRouter())
        .preferredColorScheme(.dark)
}
