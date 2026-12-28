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
            ScreenHeader(title: "My quizzes")

            PrimaryButton("New quiz", icon: "plus") {
                router.push(.newQuiz(UUID().uuidString))
            }

            if model.quizzes.isEmpty {
                EmptyStateView(icon: "list.clipboard", title: "No quizzes yet",
                               message: "Make your first quiz.")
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
                                TextLink("Delete") { quizToDelete = quiz }
                                    .frame(minHeight: MASize.hitTarget, alignment: .leading)
                            }
                        }
                    }
                }
            }

            InfoNote(text: "You can only edit drafts and returned quizzes.",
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
                ScreenHeader(contextLabel: quiz.title.isEmpty ? "Untitled" : quiz.title, title: "Delete this draft?",
                             subtitle: "\(quiz.questionCount) questions")
                InfoNote(text: "You can't undo this.",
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
            ScreenHeader(title: "Draft deleted")
            InfoNote(text: "Your other quizzes are still here.",
                     icon: "checkmark.circle")
            PrimaryButton("Back", icon: "chevron.left") { router.backToMyQuizzes() }
        }
        .navigationBarBackButtonHidden()
    }
}

#Preview("My quizzes · dark") {
    NavigationStack { MyQuizzesView().creatorDestinations() }
        .environment(CreatorRouter())
        .preferredColorScheme(.dark)
}
