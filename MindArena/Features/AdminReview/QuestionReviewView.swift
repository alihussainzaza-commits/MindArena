//
//  QuestionReviewView.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import SwiftUI

// Reviews one question: the checklist has to be complete to approve,
// and feedback is required to reject.
@MainActor
@Observable
final class QuestionReviewViewModel {
    private(set) var question: ReviewQuestion
    private(set) var position = 1
    private(set) var pendingTotal = 1
    var checks: Set<QualityCheck> = []
    var feedback = ""
    private(set) var isSaving = false
    var errorMessage: String?

    private let service: ReviewServiceProtocol

    init(question: ReviewQuestion, service: ReviewServiceProtocol? = nil) {
        self.question = question
        self.service = service ?? FirestoreReviewService()
    }

    var isPending: Bool { question.status == .pending }
    var canApprove: Bool { isPending && checks.count == QualityCheck.allCases.count && !isSaving }
    var hasFeedback: Bool { !feedback.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func load() async {
        let pending = await service.queue().filter { $0.status == .pending }
        pendingTotal = max(pending.count, 1)
        position = (pending.firstIndex { $0.id == question.id } ?? 0) + 1
    }

    func toggle(_ check: QualityCheck) {
        if checks.contains(check) { checks.remove(check) } else { checks.insert(check) }
    }

    func approve(by admin: String) async -> ReviewQuestion? {
        await save { try await self.service.approve(self.question, by: admin) }
    }

    func reject(by admin: String) async -> ReviewQuestion? {
        await save { try await self.service.reject(self.question, feedback: self.feedback, by: admin) }
    }

    private func save(_ action: @escaping () async throws -> ReviewQuestion) async -> ReviewQuestion? {
        isSaving = true
        defer { isSaving = false }
        do {
            question = try await action()
            return question
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
}

struct QuestionReviewView: View {
    @Environment(SessionStore.self) private var session
    @Environment(AdminRouter.self) private var router
    @State private var model: QuestionReviewViewModel
    @State private var showRejectSheet = false
    // On iPad the queue stays next to the question, so it decides what comes next.
    private let onDecision: ((ReviewQuestion) -> Void)?

    init(question: ReviewQuestion, onDecision: ((ReviewQuestion) -> Void)? = nil) {
        self.onDecision = onDecision
        _model = State(initialValue: QuestionReviewViewModel(question: question))
    }

    private var adminName: String { session.currentUser?.displayName ?? SeedData.admin.displayName }

    var body: some View {
        @Bindable var model = model
        let question = model.question
        RoomScreen(navigationTitle: "Review") {
            ScreenHeader(contextLabel: model.isPending ? "Submission \(model.position) of \(model.pendingTotal)" : "Admin · \(question.status.title)",
                         title: "Review a question")

            CardView {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Text(question.sourceLine)
                        .font(MAFont.contextLabel)
                        .textCase(.uppercase)
                        .foregroundStyle(Color.ma.textMuted)
                    Text("\(question.quizTitle) · By \(question.creatorName)")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    Text(question.text)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.ma.textPrimary)
                    ForEach(question.options.indices, id: \.self) { index in
                        let isCorrect = index == question.correctIndex
                        Label("\(LiveQuestion.letters[index]). \(question.options[index])\(isCorrect ? " · correct" : "")",
                              systemImage: isCorrect ? "checkmark.circle.fill" : "circle")
                            .font(MAFont.body)
                            .foregroundStyle(isCorrect ? Color.ma.textCorrect : Color.ma.textPrimary)
                    }
                    Text(question.explanation.isEmpty ? "Explanation: missing" : "Explanation: \(question.explanation)")
                        .font(MAFont.caption)
                        .foregroundStyle(question.explanation.isEmpty ? Color.ma.textWarning : Color.ma.textMuted)
                }
            }
            .accessibilityElement(children: .combine)

            if let media = question.media {
                CardView(fill: Color.ma.bgSurface) {
                    QuestionMediaView(media: media)
                }
            }

            if model.isPending {
                checklist
                feedbackField
                actions
            } else if !question.feedback.isEmpty {
                InfoNote(text: "Feedback sent: \(question.feedback)", icon: "text.bubble")
            }
        }
        .task { await model.load() }
        .sheet(isPresented: $showRejectSheet) {
            RejectionFeedbackSheet(model: model) {
                Task {
                    if let rejected = await model.reject(by: adminName) {
                        if let onDecision { onDecision(rejected) } else { router.replaceTop(with: .rejected(rejected)) }
                    }
                }
            }
        }
        .alert("Couldn't save", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var checklist: some View {
        VStack(alignment: .leading, spacing: MASpacing.sm) {
            RoomSectionHeader(title: "Quality checklist")
            ForEach(QualityCheck.allCases) { check in
                let isOn = model.checks.contains(check)
                Button {
                    model.toggle(check)
                } label: {
                    HStack(spacing: MASpacing.md) {
                        Image(systemName: isOn ? "checkmark.square.fill" : "square")
                            .font(.title3)
                            .foregroundStyle(isOn ? Color.ma.textCorrect : Color.ma.textMuted)
                        Text(check.rawValue)
                            .font(MAFont.body)
                            .foregroundStyle(Color.ma.textPrimary)
                        Spacer()
                    }
                    .frame(minHeight: MASize.hitTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
            }
        }
    }

    private var feedbackField: some View {
        @Bindable var model = model
        return MATextField(title: "Feedback to creator", text: $model.feedback,
                           placeholder: "Add a note (required when rejecting)")
    }

    private var actions: some View {
        VStack(spacing: MASpacing.sm) {
            AdaptiveStack(spacing: MASpacing.sm) {
                SecondaryButton("Reject", icon: "xmark") { showRejectSheet = true }
                PrimaryButton("Approve", icon: "checkmark", isEnabled: model.canApprove) {
                    Task {
                        if let approved = await model.approve(by: adminName) {
                            if let onDecision { onDecision(approved) } else { router.replaceTop(with: .approved(approved)) }
                        }
                    }
                }
            }
            Text(model.canApprove ? "Approval adds the question to the publishable quiz." : "Tick all three checks to approve.")
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
            Text("Rejected questions return to \(model.question.creatorName) with your feedback.")
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
        }
    }
}

// Confirms a rejection. The button stays disabled until there is feedback.
private struct RejectionFeedbackSheet: View {
    @Bindable var model: QuestionReviewViewModel
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            RoomScreen(navigationTitle: "Reject") {
                ScreenHeader(contextLabel: "Admin · Review", title: "Return with clear feedback",
                             subtitle: "Return this question only. Other approved questions keep their status.")
                MATextField(title: "Feedback (required)", text: $model.feedback,
                            placeholder: "e.g. Please explain the doubling rule in a complete sentence.")
                if !model.hasFeedback {
                    Label("Rejection is blocked until you add feedback.", systemImage: "exclamationmark.circle")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textError)
                }
                InfoNote(text: "The creator sees your exact feedback and can edit and resubmit.", icon: "text.bubble")
                VStack(spacing: MASpacing.sm) {
                    DestructiveButton(title: "Confirm rejection with feedback", icon: "arrow.uturn.backward") {
                        dismiss()
                        onConfirm()
                    }
                    .disabled(!model.hasFeedback)
                    .opacity(model.hasFeedback ? 1 : 0.5)
                    SecondaryButton("Cancel and continue reviewing") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Outcomes

struct QuestionApprovedView: View {
    let question: ReviewQuestion
    @Environment(AdminRouter.self) private var router

    var body: some View {
        RoomScreen(navigationTitle: "Approved") {
            ScreenHeader(contextLabel: "Admin · Review", title: "Question approved")
            CardView(fill: Color.ma.bgSelected) {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Label("Answer and explanation verified", systemImage: "checkmark.seal.fill")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textCorrect)
                    Text("The question is approved; \(question.creatorName) is notified.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textPrimary)
                }
            }
            .accessibilityElement(children: .combine)
            InfoNote(text: "Quiz status: awaiting remaining question approvals. A partial approval does not publish an entire quiz.",
                     icon: "info.circle")
            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Next question in queue", icon: "arrow.right") {
                    Task {
                        if let next = await FirestoreReviewService().queue().first(where: { $0.status == .pending }) {
                            router.replaceTop(with: .question(next))
                        } else {
                            router.backToQueue()
                        }
                    }
                }
                SecondaryButton("Back to review queue", icon: "chevron.left") { router.backToQueue() }
            }
        }
        .navigationBarBackButtonHidden()
    }
}

struct QuestionRejectedView: View {
    let question: ReviewQuestion
    @Environment(AdminRouter.self) private var router

    var body: some View {
        RoomScreen(navigationTitle: "Rejected") {
            ScreenHeader(contextLabel: "Admin · Review", title: "Feedback delivered",
                         subtitle: "Question returned to \(question.creatorName)")
            CardView {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Label("Status: Rejected · Revision needed", systemImage: "arrow.uturn.backward.circle.fill")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textError)
                    Text("Reason: \(question.feedback)")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textPrimary)
                }
            }
            .accessibilityElement(children: .combine)
            InfoNote(text: "This question is not playable. The creator has been notified. Reviewer, reason and timestamp are saved in the audit trail.",
                     icon: "doc.text.magnifyingglass")
            VStack(spacing: MASpacing.sm) {
                PrimaryButton("View moderation activity", icon: "chart.bar") {
                    router.replaceTop(with: .activity)
                }
                SecondaryButton("Back to review queue", icon: "chevron.left") { router.backToQueue() }
            }
        }
        .navigationBarBackButtonHidden()
    }
}

#Preview("Question review · dark") {
    NavigationStack { QuestionReviewView(question: SeedData.reviewQueue[0]).adminDestinations() }
        .environment(AdminRouter())
        .environment(SessionStore())
        .preferredColorScheme(.dark)
}

#Preview("Approved · light") {
    NavigationStack { QuestionApprovedView(question: SeedData.reviewQueue[0]) }
        .environment(AdminRouter())
        .preferredColorScheme(.light)
}

#Preview("Rejected · dark") {
    NavigationStack { QuestionRejectedView(question: SeedData.reviewQueue[5]) }
        .environment(AdminRouter())
        .preferredColorScheme(.dark)
}
