//
//  CreatorRoute.swift
//  MindArena
//
//  Created by Hamza Rasheed on 04/12/2026.
//

import SwiftUI

// Screens in the quiz creator flow.
enum CreatorRoute: Hashable {
    case myQuizzes
    case editor(String)
    // A quiz that isn't saved yet.
    case newQuiz(String)
    case preview(String)
    case submitted(String)
    case feedback(String)
    case aiStudio(String)
    case deleted
}

// The creator's navigation path, so outcome screens can jump back.
@MainActor
@Observable
final class CreatorRouter {
    var path: [CreatorRoute] = []

    func push(_ route: CreatorRoute) {
        path.append(route)
    }

    func replaceTop(with route: CreatorRoute) {
        if !path.isEmpty { path.removeLast() }
        path.append(route)
    }

    func popToRoot() {
        path.removeAll()
    }

    // Back to the editor the AI studio was opened from, or opens it.
    func backToEditor(_ id: String) {
        if let index = path.lastIndex(where: { $0 == .editor(id) || $0 == .newQuiz(id) }), index < path.count - 1 {
            path.removeSubrange((index + 1)...)
        } else {
            replaceTop(with: .newQuiz(id))
        }
    }

    // Goes back to the quiz list, or opens it if it isn't in the path.
    func backToMyQuizzes() {
        if let index = path.firstIndex(of: .myQuizzes) {
            path.removeSubrange((index + 1)...)
        } else {
            path = [.myQuizzes]
        }
    }
}

extension View {
    func creatorDestinations() -> some View {
        navigationDestination(for: CreatorRoute.self) { route in
            switch route {
            case .myQuizzes: MyQuizzesView()
            // The id makes a new screen when one editor replaces another,
            // otherwise SwiftUI keeps showing the old quiz.
            case .editor(let id): QuizEditorView(quizID: id).id(id)
            case .newQuiz(let id): QuizEditorView(quizID: id, isNew: true).id(id)
            case .preview(let id): QuizPreviewView(quizID: id)
            case .submitted(let id): QuizSubmittedView(quizID: id)
            case .feedback(let id): RejectedQuizFeedbackView(quizID: id)
            case .aiStudio(let id): AIStudioView(quizID: id)
            case .deleted: QuizDeletedView()
            }
        }
    }
}

// The Quiz Creator's tab bar: Quizzes · Events · Insights · Profile.
struct CreatorTabs: View {
    @State private var router = CreatorRouter()

    var body: some View {
        TabView {
            Tab("Quizzes", systemImage: "list.clipboard") {
                NavigationStack(path: $router.path) {
                    CreatorDashboardView().creatorDestinations()
                }
                .environment(router)
            }
            Tab("Events", systemImage: "calendar") {
                NavigationStack { SectionPlaceholder(role: .quizCreator, title: "Events") }
            }
            Tab("Insights", systemImage: "chart.bar") {
                NavigationStack { SectionPlaceholder(role: .quizCreator, title: "Insights") }
            }
            Tab("Profile", systemImage: "person.crop.circle") {
                NavigationStack { ProfileView(role: .quizCreator) }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(Color.ma.primary)
    }
}
