//
//  AIStudioView.swift
//  MindArena
//
//  Created by Hamza Rasheed on 04/12/2026.
//

import SwiftUI

// Asks the AI for questions and lets the creator review each draft.
// Nothing is added to the quiz until the creator chooses to.
@MainActor
@Observable
final class AIStudioViewModel {
    var request = AIRequest()
    private(set) var drafts: [QuizQuestion] = []
    private(set) var index = 0
    private(set) var isGenerating = false
    private(set) var failed = false
    private(set) var addedCount = 0
    private(set) var addFailed = false
    var editing: QuizQuestion?

    private let quizID: String
    private let service: QuizServiceProtocol

    init(quizID: String, service: QuizServiceProtocol? = nil) {
        self.quizID = quizID
        self.service = service ?? FirestoreQuizService()
    }

    var current: QuizQuestion? { drafts.indices.contains(index) ? drafts[index] : nil }

    func generate() async {
        guard request.isValid, !isGenerating else { return }
        isGenerating = true
        failed = false
        defer { isGenerating = false }
        do {
            // The quiz's category and questions guide the AI and stop repeats.
            let quiz = await service.quizzes().first { $0.id == quizID }
            request.category = quiz?.category
            request.avoid = (quiz?.questions ?? []).map(\.text).filter { !$0.trimmed.isEmpty }
            drafts = try await service.generate(request)
            index = 0
        } catch {
            // The topic, settings and existing drafts are kept.
            failed = true
        }
    }

    func next() {
        guard !drafts.isEmpty else { return }
        index = (index + 1) % drafts.count
    }

    // Swaps the current draft for a different one.
    func regenerate() async {
        guard let current, let replacement = await replacementDraft(for: current) else { return }
        drafts[index] = replacement
    }

    func discard() {
        guard drafts.indices.contains(index) else { return }
        drafts.remove(at: index)
        index = min(index, max(drafts.count - 1, 0))
    }

    func saveEdit(_ question: QuizQuestion) {
        guard let position = drafts.firstIndex(where: { $0.id == question.id }) else { return }
        drafts[position] = question
    }

    func addCurrentToQuiz() async {
        guard let question = current else { return }
        // Opened for a brand-new quiz, so it's created with the first question.
        var quiz = await service.quizzes().first { $0.id == quizID }
            ?? CreatorQuiz.blank(id: quizID, title: request.suggestedTitle,
                                 category: request.category ?? .reasoning)
        let added = QuizQuestion(id: UUID().uuidString, text: question.text, options: question.options,
                                 correctIndex: question.correctIndex, explanation: question.explanation,
                                 isAIGenerated: true)
        // An empty starter question is replaced by the first added one.
        if quiz.questions.count == 1, quiz.questions.first?.text.trimmed.isEmpty == true {
            quiz.questions = [added]
        } else {
            quiz.questions.append(added)
        }
        do {
            try await service.save(quiz)
        } catch {
            addFailed = true
            return
        }
        addFailed = false
        addedCount += 1
        discard()
    }

    // Asks the AI for one new question that isn't already in the drafts.
    private func replacementDraft(for draft: QuizQuestion) async -> QuizQuestion? {
        var single = request
        single.count = 1
        single.avoid = request.avoid + drafts.map(\.text)
        isGenerating = true
        defer { isGenerating = false }
        return try? await service.generate(single).first { new in !drafts.contains { $0.text == new.text } }
    }
}

struct AIStudioView: View {
    let quizID: String
    @Environment(CreatorRouter.self) private var router
    @State private var model: AIStudioViewModel

    init(quizID: String) {
        self.quizID = quizID
        _model = State(initialValue: AIStudioViewModel(quizID: quizID))
    }

    var body: some View {
        @Bindable var model = model
        RoomScreen(navigationTitle: "AI studio") {
            ScreenHeader(title: "AI questions")

            if model.failed {
                failureCard
            }

            VStack(alignment: .trailing, spacing: MASpacing.xs) {
                MATextField(title: "Describe the questions", text: $model.request.topic,
                            placeholder: "e.g. Number patterns for beginners. Use small numbers and different rules.",
                            lines: 5)
                    .onChange(of: model.request.topic) { _, topic in
                        if topic.count > AIRequest.maxLength { model.request.topic = String(topic.prefix(AIRequest.maxLength)) }
                    }
                Text("\(model.request.topic.count)/\(AIRequest.maxLength)")
                    .font(MAFont.caption)
                    .monospacedDigit()
                    .foregroundStyle(Color.ma.textMuted)
                    .accessibilityLabel("\(model.request.topic.count) of \(AIRequest.maxLength) characters")
            }

            HStack(spacing: MASpacing.md) {
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Text("Difficulty").font(MAFont.caption.weight(.medium)).foregroundStyle(Color.ma.textMuted)
                    Picker("Difficulty", selection: $model.request.difficulty) {
                        ForEach(Difficulty.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .tint(Color.ma.textLink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Text("Questions").font(MAFont.caption.weight(.medium)).foregroundStyle(Color.ma.textMuted)
                    Picker("Questions", selection: $model.request.count) {
                        ForEach(AIRequest.counts, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.menu)
                    .tint(Color.ma.textLink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            PrimaryButton(model.isGenerating ? "Working…" : (model.failed ? "Try again" : "Make questions"),
                          icon: "sparkles", isEnabled: model.request.isValid && !model.isGenerating) {
                Task { await model.generate() }
            }
            if model.isGenerating { ProgressView().frame(maxWidth: .infinity) }

            if let draft = model.current {
                preview(draft)
            } else if model.addedCount > 0 {
                InfoNote(text: "\(model.addedCount) question\(model.addedCount == 1 ? "" : "s") added.",
                         icon: "checkmark.circle")
                PrimaryButton("Back", icon: "chevron.left") { router.backToEditor(quizID) }
            }

            InfoNote(text: "AI can be wrong. Check every question. An admin approves them.",
                     icon: "sparkles")

            // Lets the failure screen be tested with sample data. Real AI ignores it, so it's hidden.
            if !FirestoreRoomService().syncsLive {
                Toggle("Simulate service unavailable", isOn: Binding(
                    get: { MockQuizService.shared.simulateAIFailure },
                    set: { MockQuizService.shared.simulateAIFailure = $0 }
                ))
                .font(MAFont.caption)
                .tint(Color.ma.primary)
            }
        }
        .sheet(item: $model.editing) { question in
            EditAIQuestionSheet(question: question) { model.saveEdit($0) }
        }
    }

    private var failureCard: some View {
        CardView(fill: Color.ma.bgSurface) {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Label("Question generation unavailable", systemImage: "exclamationmark.triangle.fill")
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textError)
                Text("AI didn't answer. Your work is saved.")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                SecondaryButton("Write your own", icon: "pencil") {
                    router.backToEditor(quizID)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func preview(_ draft: QuizQuestion) -> some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            HStack {
                RoomSectionHeader(title: "Draft \(model.index + 1) of \(model.drafts.count)")
                if model.drafts.count > 1 { TextLink("Next") { model.next() } }
            }
            CardView {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Label("AI Draft – Not yet added", systemImage: "sparkles")
                        .font(MAFont.contextLabel)
                        .textCase(.uppercase)
                        .foregroundStyle(Color.ma.textWarning)
                    Text(draft.text)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.ma.textPrimary)
                    ForEach(draft.options.indices, id: \.self) { option in
                        Label("\(LiveQuestion.letters[option]). \(draft.options[option])",
                              systemImage: option == draft.correctIndex ? "checkmark.circle.fill" : "circle")
                            .font(MAFont.body)
                            .foregroundStyle(option == draft.correctIndex ? Color.ma.textCorrect : Color.ma.textPrimary)
                    }
                    Text("Explanation: \(draft.explanation)")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: MASpacing.sm) {
                SecondaryButton("Edit", icon: "pencil") { model.editing = draft }
                SecondaryButton("New one", icon: "arrow.clockwise") { Task { await model.regenerate() } }
            }
            SecondaryButton("Discard", icon: "trash") { model.discard() }
            PrimaryButton("Add", icon: "plus") {
                Task { await model.addCurrentToQuiz() }
            }
            if model.addFailed {
                Label("Couldn't add it. Check your connection.",
                      systemImage: "exclamationmark.triangle")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textError)
            }
        }
    }
}

// Lets the creator fix a draft before adding it.
private struct EditAIQuestionSheet: View {
    @State var question: QuizQuestion
    let onSave: (QuizQuestion) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Question") {
                    TextField("Question text", text: $question.text, axis: .vertical)
                }
                Section("Answers") {
                    ForEach(question.options.indices, id: \.self) { index in
                        HStack {
                            Button {
                                question.correctIndex = index
                            } label: {
                                Image(systemName: question.correctIndex == index ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(question.correctIndex == index ? Color.ma.textCorrect : Color.ma.textMuted)
                                    .frame(width: MASize.hitTarget, height: MASize.hitTarget)
                            }
                            .buttonStyle(.pressable)
                            .accessibilityLabel("Mark \(LiveQuestion.letters[index]) as correct")
                            TextField("Answer \(LiveQuestion.letters[index])", text: $question.options[index])
                        }
                    }
                }
                Section("Explanation") {
                    TextField("Explanation", text: $question.explanation, axis: .vertical)
                }
            }
            .screenTitle("Edit question", always: true)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(question)
                        dismiss()
                    }
                    .disabled(!question.isComplete)
                }
            }
        }
    }
}

#Preview("AI studio · dark") {
    NavigationStack { AIStudioView(quizID: "cq-extension") }
        .environment(CreatorRouter())
        .preferredColorScheme(.dark)
}
