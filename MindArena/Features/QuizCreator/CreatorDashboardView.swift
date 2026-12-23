//
//  CreatorDashboardView.swift
//  MindArena
//
//  Created by Hamza Rasheed on 04/12/2026.
//

import SwiftUI

// Loads the creator's quizzes and the counts for the dashboard.
@MainActor
@Observable
final class MyQuizzesViewModel {
    private(set) var quizzes: [CreatorQuiz] = []

    private let service: QuizServiceProtocol

    init(service: QuizServiceProtocol? = nil) {
        self.service = service ?? FirestoreQuizService()
    }

    var stats: CreatorStats {
        CreatorStats(published: quizzes.filter { $0.status == .published }.count,
                     drafts: quizzes.filter { $0.status == .draft }.count,
                     inReview: quizzes.filter { $0.status == .inReview }.count)
    }

    var returned: CreatorQuiz? { quizzes.first { $0.status == .returned } }

    func load() async {
        quizzes = await service.quizzes()
    }
}

struct CreatorDashboardView: View {
    @Environment(SessionStore.self) private var session
    @Environment(CreatorRouter.self) private var router
    @State private var model = MyQuizzesViewModel()

    private var name: String { session.currentUser?.displayName ?? SeedData.quizCreator.displayName }

    var body: some View {
        RoomScreen(navigationTitle: "Quizzes") {
            ScreenHeader(contextLabel: "Quiz Creator · \(name)",
                         title: "Your quiz workspace",
                         subtitle: "Create original questions, use AI for ideas, and submit quality quizzes for review.")

            HStack(spacing: MASpacing.md) {
                MetricTile(value: "\(model.stats.published)", label: "Published", icon: "checkmark.seal")
                MetricTile(value: "\(model.stats.drafts)", label: "Drafts", icon: "pencil")
                MetricTile(value: "\(model.stats.inReview)", label: "In review", icon: "hourglass")
            }

            VStack(spacing: MASpacing.sm) {
                // Nothing is saved until the creator saves or adds a question.
                PrimaryButton("Create quiz", icon: "plus") {
                    router.push(.newQuiz(UUID().uuidString))
                }
                SecondaryButton("Generate with AI", icon: "sparkles") {
                    router.push(.aiStudio(UUID().uuidString))
                }
            }

            VStack(alignment: .leading, spacing: MASpacing.md) {
                RoomSectionHeader(title: "Recent quizzes", actionTitle: "View all") {
                    router.push(.myQuizzes)
                }
                VStack(spacing: MASpacing.sm) {
                    ForEach(model.quizzes.prefix(3)) { quiz in
                        Button {
                            router.push(.editor(quiz.id))
                        } label: {
                            QuizRowCard(quiz: quiz)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if let returned = model.returned {
                CardView(fill: Color.ma.bgSelected) {
                    VStack(alignment: .leading, spacing: MASpacing.sm) {
                        Label("Review update", systemImage: "arrow.uturn.backward.circle")
                            .font(MAFont.section)
                            .foregroundStyle(Color.ma.textWarning)
                        Text(returned.feedback.isEmpty ? "\(returned.title) was returned. Make the changes and submit it again."
                                                       : "\(returned.title) was returned: \(returned.feedback)")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textPrimary)
                        TextLink("Open feedback") { router.push(.feedback(returned.id)) }
                    }
                }
            }
        }
        // Reload each time so changes made in the editor show up here.
        .onAppear { Task { await model.load() } }
    }
}

// A quiz in a list: its title, details and status (icon + text).
struct QuizRowCard: View {
    let quiz: CreatorQuiz

    var body: some View {
        HStack(spacing: MASpacing.md) {
            CategoryIconTile(category: quiz.category)
            VStack(alignment: .leading, spacing: 2) {
                Text(quiz.title.isEmpty ? "Untitled quiz" : quiz.title)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Text("\(quiz.categoryName) · \(quiz.questionCount) questions\(quiz.revisionOf == nil ? "" : " · New version")")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            Spacer()
            Label(quiz.status.title, systemImage: quiz.status.icon)
                .font(MAFont.caption.weight(.semibold))
                .foregroundStyle(statusColor)
        }
        .padding(MASpacing.md)
        .background(Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(Color.ma.borderInk, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    private var statusColor: Color {
        switch quiz.status {
        case .published: Color.ma.correct
        case .returned: Color.ma.textWarning
        case .draft, .inReview: Color.ma.textMuted
        }
    }
}

#Preview("Creator dashboard · dark") {
    CreatorTabs()
        .environment({
            let store = SessionStore()
            store.debugSignIn(as: SeedData.quizCreator)
            return store
        }())
        .preferredColorScheme(.dark)
}
