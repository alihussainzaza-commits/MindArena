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
    private(set) var isLoading = true
    // iPad only: the question open next to the list, and the last decision made.
    var selected: ReviewQuestion?
    private(set) var lastDecision: String?
    var tab: ReviewStatus = .pending

    private let service: ReviewServiceProtocol

    init(service: ReviewServiceProtocol? = nil) {
        self.service = service ?? FirestoreReviewService()
    }

    func count(_ status: ReviewStatus) -> Int {
        questions.filter { $0.status == status }.count
    }

    // Questions in the selected tab, grouped by quiz.
    // By id, because a new version has the same title as the old quiz.
    var groups: [(id: String, quiz: String, questions: [ReviewQuestion])] {
        let filtered = questions.filter { $0.status == tab }
        // The sample questions have no quiz id.
        func key(_ question: ReviewQuestion) -> String { question.quizId.isEmpty ? question.quizTitle : question.quizId }
        let ids = filtered.map(key).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        return ids.map { id in
            let inQuiz = filtered.filter { key($0) == id }
            return (id, inQuiz.first?.quizTitle ?? "Quiz", inQuiz)
        }
    }

    func load() async {
        questions = await service.queue()
        isLoading = false
    }

    func selectFirstPending() {
        if selected == nil { selected = questions.first { $0.status == .pending } }
    }

    // After a decision the next pending question opens by itself.
    func decided(_ question: ReviewQuestion) async {
        lastDecision = question.status == .approved
            ? "Approved"
            : "Sent back to \(question.creatorName)"
        await load()
        selected = questions.first { $0.status == .pending }
    }
}

struct AdminReviewQueueView: View {
    @Environment(AdminRouter.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var model = ReviewQueueViewModel()

    // iPad shows the queue and the question side by side.
    private var isSplit: Bool { sizeClass == .regular && !typeSize.isAccessibilitySize }

    var body: some View {
        Group {
            if isSplit {
                HStack(spacing: 0) {
                    queueList
                        .frame(width: 340)
                    Divider()
                    detail
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                queueList
            }
        }
        .maScreenBackground()
        // Reload each time so approvals made on the next screen show up here.
        .onAppear {
            Task {
                await model.load()
                if isSplit { model.selectFirstPending() }
            }
        }
    }

    @ViewBuilder private var detail: some View {
        if let question = model.selected {
            QuestionReviewView(question: question) { decided in
                Task { await model.decided(decided) }
            }
            // A new question starts with an empty checklist.
            .id(question.id)
        } else {
            EmptyStateView(icon: "checkmark.shield", title: "Pick a question",
                           message: "It opens here.")
                .padding(MASpacing.page)
        }
    }

    private func open(_ question: ReviewQuestion) {
        if isSplit { model.selected = question } else { router.push(.question(question)) }
    }

    private var queueList: some View {
        @Bindable var model = model
        return RoomScreen(navigationTitle: "Review queue") {
            ScreenHeader(title: "Review queue",
                         subtitle: "\(model.count(.pending)) to review")

            SegmentedTabs(options: ReviewStatus.allCases,
                          titleFor: { "\($0.title) (\(model.count($0)))" },
                          selection: $model.tab)

            if isSplit, let lastDecision = model.lastDecision {
                InfoNote(text: lastDecision, icon: "checkmark.circle")
            }

            if model.isLoading {
                LoadingView()
            } else if model.groups.isEmpty {
                EmptyStateView(icon: "checkmark.seal", title: "Nothing here",
                               message: model.tab == .pending ? "All done!" : nil)
            } else {
                ForEach(model.groups, id: \.id) { group in
                    VStack(alignment: .leading, spacing: MASpacing.sm) {
                        RoomSectionHeader(title: group.quiz)
                        ForEach(group.questions) { question in
                            Button {
                                open(question)
                            } label: {
                                ListRow(title: question.text,
                                        detail: question.sourceLine,
                                        icon: question.source == .ai ? "sparkles" : "pencil",
                                        tint: question.category.color,
                                        trailing: question.status == .pending ? "Review" : "View")
                            }
                            .buttonStyle(.pressable)
                            .accessibilityAddTraits(isSplit && model.selected?.id == question.id ? .isSelected : [])
                            .overlay(
                                RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                                    .stroke(Color.ma.primary, lineWidth: isSplit && model.selected?.id == question.id ? 2 : 0)
                            )
                        }
                    }
                }
            }

            InfoNote(text: "A quiz is published when every question is approved.",
                     icon: "info.circle")
        }
    }
}

#Preview("Review queue · dark") {
    NavigationStack { AdminReviewQueueView().adminDestinations() }
        .environment(AdminRouter())
        .environment(SessionStore())
        .preferredColorScheme(.dark)
}

#Preview("Review queue · light") {
    NavigationStack { AdminReviewQueueView().adminDestinations() }
        .environment(AdminRouter())
        .environment(SessionStore())
        .preferredColorScheme(.light)
}
