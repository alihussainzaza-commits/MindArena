//
//  QuizEditorView.swift
//  MindArena
//
//  Created by Hamza Rasheed on 04/12/2026.
//

import SwiftUI

// Edits one quiz: its details and its questions, one question at a time.
@MainActor
@Observable
final class QuizEditorViewModel {
    var quiz: CreatorQuiz?
    var current = 0
    private(set) var isSaved = false

    private let quizID: String
    private let service: QuizServiceProtocol

    init(quizID: String, service: QuizServiceProtocol? = nil) {
        self.quizID = quizID
        self.service = service ?? MockQuizService.shared
    }

    var question: QuizQuestion? {
        guard let quiz, quiz.questions.indices.contains(current) else { return nil }
        return quiz.questions[current]
    }

    func load() async {
        guard quiz == nil else { return }
        quiz = await service.quizzes().first { $0.id == quizID }
    }

    func updateQuestion(_ change: (inout QuizQuestion) -> Void) {
        guard var quiz, quiz.questions.indices.contains(current) else { return }
        change(&quiz.questions[current])
        self.quiz = quiz
        isSaved = false
    }

    func addQuestion() {
        quiz?.questions.append(QuizQuestion(id: UUID().uuidString))
        current = (quiz?.questions.count ?? 1) - 1
    }

    func deleteQuestion() {
        guard var quiz, quiz.questions.count > 1 else { return }
        quiz.questions.remove(at: current)
        current = min(current, quiz.questions.count - 1)
        self.quiz = quiz
    }

    func saveDraft() async {
        guard var quiz else { return }
        // Returned quizzes go back to draft once they are edited.
        if quiz.status == .returned { quiz.status = .draft }
        self.quiz = quiz
        await service.save(quiz)
        isSaved = true
    }

    func submit() async -> Bool {
        guard let quiz, quiz.canSubmit else { return false }
        self.quiz = await service.submit(quiz)
        return true
    }
}

struct QuizEditorView: View {
    @Environment(CreatorRouter.self) private var router
    @State private var model: QuizEditorViewModel
    @State private var showMedia = false
    private let quizID: String

    init(quizID: String) {
        self.quizID = quizID
        _model = State(initialValue: QuizEditorViewModel(quizID: quizID))
    }

    var body: some View {
        @Bindable var model = model
        Group {
            if model.quiz != nil {
                editor
            } else {
                ProgressView("Loading quiz…").frame(maxWidth: .infinity, maxHeight: .infinity).maScreenBackground()
            }
        }
        .task { await model.load() }
    }

    private var editor: some View {
        Form {
            Section("Quiz details") {
                TextField("Quiz title", text: Binding(
                    get: { model.quiz?.title ?? "" },
                    set: { model.quiz?.title = $0 }
                ))
                if let quiz = model.quiz, !quiz.title.isEmpty, !quiz.isTitleValid {
                    Label("Titles must be 2–40 characters.", systemImage: "exclamationmark.circle")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textError)
                }
                Picker("Category", selection: Binding(
                    get: { model.quiz?.category ?? .reasoning },
                    set: { model.quiz?.category = $0 }
                )) {
                    ForEach(SeedData.categories, id: \.token) { Text($0.name).tag($0.token) }
                }
                Picker("Difficulty", selection: Binding(
                    get: { model.quiz?.difficulty ?? .medium },
                    set: { model.quiz?.difficulty = $0 }
                )) {
                    ForEach(Difficulty.allCases) { Text("\($0.title) · \($0.basePoints) pts").tag($0) }
                }
                Picker("Time / question", selection: Binding(
                    get: { model.quiz?.timePerQuestion ?? 20 },
                    set: { model.quiz?.timePerQuestion = $0 }
                )) {
                    ForEach(RoomSettings.timerOptions, id: \.self) { Text("\($0) seconds").tag($0) }
                }
                Text("Difficulty sets the question value. The timer is set separately.")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            .listRowBackground(Color.ma.bgSurface)

            if let quiz = model.quiz, let question = model.question {
                Section("Question \(model.current + 1) of \(quiz.questions.count)") {
                    questionPicker(count: quiz.questions.count)
                    TextField("Question text", text: Binding(
                        get: { question.text },
                        set: { value in model.updateQuestion { $0.text = value } }
                    ), axis: .vertical)
                    ForEach(question.options.indices, id: \.self) { index in
                        answerRow(index: index, question: question)
                    }
                    TextField("Answer explanation", text: Binding(
                        get: { question.explanation },
                        set: { value in model.updateQuestion { $0.explanation = value } }
                    ), axis: .vertical)
                }
                .listRowBackground(Color.ma.bgSurface)

                Section("Media") {
                    if let media = question.media {
                        Label("\(media.kind.title) attached · \(media.altText)", systemImage: media.kind.icon)
                            .font(MAFont.caption)
                        Button("Remove attachment", role: .destructive) {
                            model.updateQuestion { $0.media = nil }
                        }
                    } else {
                        Button {
                            showMedia = true
                        } label: {
                            Label("Add image, audio or video", systemImage: "paperclip")
                        }
                    }
                }
                .listRowBackground(Color.ma.bgSurface)

                Section {
                    Button { model.addQuestion() } label: { Label("Add question", systemImage: "plus") }
                    if quiz.questions.count > 1 {
                        Button("Delete question", role: .destructive) { model.deleteQuestion() }
                    }
                }
                .listRowBackground(Color.ma.bgSurface)
            }

            Section {
                actions
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
        }
        .foregroundStyle(Color.ma.textPrimary)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: MASpacing.readableWidth)
        .frame(maxWidth: .infinity)
        .maScreenBackground()
        .navigationTitle(model.quiz?.status == .draft ? "Edit draft" : "Edit quiz")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    router.push(.aiStudio(quizID))
                } label: {
                    Label("Generate with AI", systemImage: "sparkles")
                }
            }
        }
        .sheet(isPresented: $showMedia) {
            QuestionMediaSheet { media in
                model.updateQuestion { $0.media = media }
            }
        }
    }

    // Small buttons to jump between questions.
    private func questionPicker(count: Int) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(0..<count, id: \.self) { index in
                    Button("\(index + 1)") { model.current = index }
                        .font(MAFont.caption.weight(.semibold))
                        .frame(width: MASize.hitTarget, height: 36)
                        .background(index == model.current ? Color.ma.primary : Color.ma.bgSelected)
                        .foregroundStyle(index == model.current ? Color.ma.textOnPrimary : Color.ma.textPrimary)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                        .accessibilityLabel("Question \(index + 1)")
                }
            }
        }
    }

    // One answer. The check icon marks the correct one.
    private func answerRow(index: Int, question: QuizQuestion) -> some View {
        HStack {
            Button {
                model.updateQuestion { $0.correctIndex = index }
            } label: {
                Image(systemName: question.correctIndex == index ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(question.correctIndex == index ? Color.ma.correct : Color.ma.textMuted)
                    .frame(width: MASize.hitTarget, height: MASize.hitTarget)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Mark \(LiveQuestion.letters[index]) as the correct answer")
            .accessibilityAddTraits(question.correctIndex == index ? .isSelected : [])
            TextField("Answer \(LiveQuestion.letters[index])", text: Binding(
                get: { question.options[index] },
                set: { value in model.updateQuestion { $0.options[index] = value } }
            ))
        }
    }

    private var actions: some View {
        VStack(spacing: MASpacing.sm) {
            if model.isSaved {
                Label("Draft saved", systemImage: "checkmark.circle.fill")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(Color.ma.correct)
            }
            SecondaryButton("Preview quiz", icon: "eye") {
                Task {
                    await model.saveDraft()
                    router.push(.preview(quizID))
                }
            }
            HStack(spacing: MASpacing.sm) {
                SecondaryButton("Save draft", icon: "square.and.arrow.down") {
                    Task { await model.saveDraft() }
                }
                PrimaryButton("Submit for review", icon: "paperplane",
                              isEnabled: model.quiz?.canSubmit ?? false) {
                    Task { if await model.submit() { router.replaceTop(with: .submitted(quizID)) } }
                }
            }
            if !(model.quiz?.canSubmit ?? false) {
                Text("To submit, give the quiz a title and fill in every question, answer and explanation.")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
        }
    }
}

// MARK: - Media

// Picks an attachment type. Files aren't uploaded yet, so a sample is attached.
struct QuestionMediaSheet: View {
    let onAttach: (QuestionMedia) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var kind: MediaKind = .image
    @State private var altText = ""
    @State private var attached = false

    var body: some View {
        NavigationStack {
            RoomScreen(navigationTitle: "Media") {
                if attached {
                    ScreenHeader(contextLabel: "Quiz Creator · Media", title: "Attachment ready")
                    InfoNote(text: "Sample \(kind.title.lowercased()) attached. Text alternative saved. The attachment will be included in admin review.",
                             icon: "checkmark.circle")
                    PrimaryButton("Back to question", icon: "chevron.left") {
                        onAttach(QuestionMedia(kind: kind, altText: altText.trimmed))
                        dismiss()
                    }
                } else {
                    ScreenHeader(contextLabel: "Quiz Creator · Media", title: "Add context to a question",
                                 subtitle: "Choose a supported attachment. Always provide a text alternative so everyone can understand the question.")
                    VStack(spacing: MASpacing.sm) {
                        ForEach(MediaKind.allCases) { option in
                            RadioCard(title: option.title, subtitle: "Up to \(option.limitMB) MB",
                                      icon: option.icon, isSelected: kind == option) { kind = option }
                        }
                    }
                    MATextField(title: "Text alternative / transcript", text: $altText,
                                placeholder: "e.g. A sequence of four numbers, doubling each time.")
                    InfoNote(text: "One attachment per question. Media and transcripts are reviewed together.", icon: "info.circle")
                    PrimaryButton("Attach sample \(kind.title.lowercased())", icon: "paperclip",
                                  isEnabled: !altText.trimmed.isEmpty) { attached = true }
                    if altText.trimmed.isEmpty {
                        Text("A text alternative is required.")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                    }
                    SecondaryButton("Cancel") { dismiss() }
                }
            }
        }
    }
}

#Preview("Editor · dark") {
    NavigationStack { QuizEditorView(quizID: "cq-extension") }
        .environment(CreatorRouter())
        .preferredColorScheme(.dark)
}

#Preview("Media · light") {
    QuestionMediaSheet { _ in }
        .preferredColorScheme(.light)
}
