//
//  AdminReviewQueueView.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import SwiftUI

@MainActor
@Observable
final class ReviewQueueViewModel {
    private(set) var questions: [ReviewQuestion] = []
    var tab: ReviewStatus = .pending

    private let service: ReviewServiceProtocol

    init(service: ReviewServiceProtocol? = nil) {
        self.service = service ?? FirestoreReviewService()
    }

    func count(_ status: ReviewStatus) -> Int {
        questions.filter { $0.status == status }.count
    }

    // Questions in the selected tab, grouped by quiz.
    var groups: [(quiz: String, questions: [ReviewQuestion])] {
        let filtered = questions.filter { $0.status == tab }
        let titles = filtered.map(\.quizTitle).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        return titles.map { title in (title, filtered.filter { $0.quizTitle == title }) }
    }

    func load() async {
        questions = await service.queue()
    }
}

struct AdminReviewQueueView: View {
    @Environment(AdminRouter.self) private var router
    @State private var model = ReviewQueueViewModel()

    var body: some View {
        @Bindable var model = model
        RoomScreen(navigationTitle: "Review queue") {
            ScreenHeader(contextLabel: "Admin · Review queue",
                         title: "Keep the arena accurate",
                         subtitle: "\(model.count(.pending)) questions await review")

            SegmentedTabs(options: ReviewStatus.allCases,
                          titleFor: { "\($0.title) (\(model.count($0)))" },
                          selection: $model.tab)

            if model.groups.isEmpty {
                EmptyStateView(icon: "checkmark.seal", title: "Nothing here",
                               message: model.tab == .pending ? "Every submitted question has been reviewed." : nil)
            } else {
                ForEach(model.groups, id: \.quiz) { group in
                    VStack(alignment: .leading, spacing: MASpacing.sm) {
                        RoomSectionHeader(title: group.quiz)
                        ForEach(group.questions) { question in
                            Button {
                                router.push(.question(question))
                            } label: {
                                ListRow(title: question.text,
                                        detail: question.sourceLine,
                                        icon: question.source == .ai ? "sparkles" : "pencil",
                                        tint: question.category.color,
                                        trailing: question.status == .pending ? "Review" : "View")
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            InfoNote(text: "Review at question level; a quiz publishes only when every question is approved. Incorrect published questions can be reported by players and removed from future matches after review.",
                     icon: "info.circle")
        }
        // Reload each time so approvals made on the next screen show up here.
        .onAppear { Task { await model.load() } }
    }
}

#Preview("Review queue · dark") {
    NavigationStack { AdminReviewQueueView().adminDestinations() }
        .environment(AdminRouter())
        .environment(SessionStore())
        .preferredColorScheme(.dark)
}
