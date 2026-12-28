//
//  QuizEditorView.swift
//  MindArena
//
//  Created by Hamza Rasheed on 04/12/2026.
//

import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

// Edits one quiz: its details and its questions, one question at a time.
@MainActor
@Observable
final class QuizEditorViewModel {
    var quiz: CreatorQuiz?
    var current = 0
    private(set) var isSaved = false
    private(set) var isSaving = false
    private(set) var isLoaded = false
    var errorMessage: String?

    private let quizID: String
    // A new quiz only exists here until the creator saves it.
    private let isNew: Bool
    private let service: QuizServiceProtocol

    init(quizID: String, isNew: Bool = false, service: QuizServiceProtocol? = nil) {
        self.quizID = quizID
        self.isNew = isNew
        self.service = service ?? FirestoreQuizService()
    }

    var question: QuizQuestion? {
        guard let quiz, quiz.questions.indices.contains(current) else { return nil }
        return quiz.questions[current]
    }

    var isLocked: Bool { !(quiz?.status.canEdit ?? true) }

    // Nothing typed in yet.
    var isBlank: Bool {
        guard let quiz else { return true }
        return quiz.title.trimmed.isEmpty && quiz.questions.allSatisfy { $0.text.trimmed.isEmpty }
    }

    func load() async {
        guard quiz == nil else { return }
        if let saved = await service.quizzes().first(where: { $0.id == quizID }) {
            quiz = saved
        } else if isNew {
            quiz = CreatorQuiz.blank(id: quizID)
        }
        isLoaded = true
    }

    // Gets the saved copy again. The AI studio saves its questions straight to the
    // quiz, and saving the old copy here afterwards would delete them.
    func reload() async {
        guard let saved = await service.quizzes().first(where: { $0.id == quizID }) else { return }
        quiz = saved
        current = min(current, max(saved.questions.count - 1, 0))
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
        isSaved = false
    }

    func deleteQuestion() {
        guard var quiz, quiz.questions.count > 1 else { return }
        quiz.questions.remove(at: current)
        current = min(current, quiz.questions.count - 1)
        self.quiz = quiz
        isSaved = false
    }

    @discardableResult
    func saveDraft() async -> Bool {
        guard var quiz, quiz.status.canEdit else { return false }
        // Returned quizzes go back to draft once they are edited.
        if quiz.status == .returned { quiz.status = .draft }
        isSaving = true
        defer { isSaving = false }
        do {
            try await service.save(quiz)
            self.quiz = quiz
            isSaved = true
            return true
        } catch {
            isSaved = false
            errorMessage = "The draft couldn't be saved. Check your connection and try again."
            return false
        }
    }

    // Saves any changes before the AI studio adds to the quiz. A new quiz with
    // nothing in it is left for the AI studio to create with its first question.
    func saveBeforeAI() async -> Bool {
        if isNew && isBlank { return true }
        return await saveDraft()
    }

    func submit() async -> Bool {
        guard let quiz, quiz.canSubmit else { return false }
        do {
            self.quiz = try await service.submit(quiz)
            return true
        } catch {
            errorMessage = "The quiz couldn't be submitted. Check your connection and try again."
            return false
        }
    }

    // Published quizzes can't change, because hosts are using them. Editing makes a
    // new version as a draft, and it replaces the old one once the admin approves it.
    func newVersion() async -> String? {
        guard let quiz, quiz.status == .published else { return nil }
        if let open = await service.quizzes().first(where: { $0.revisionOf == quiz.id && $0.status != .published }) {
            return open.id
        }
        let copy = quiz.newVersion(id: UUID().uuidString)
        do {
            try await service.save(copy)
            return copy.id
        } catch {
            errorMessage = "The new version couldn't be created. Check your connection and try again."
            return nil
        }
    }
}

struct QuizEditorView: View {
    @Environment(CreatorRouter.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var model: QuizEditorViewModel
    @State private var showMedia = false
    // Set while the AI studio is open, so the quiz is loaded again on the way back.
    @State private var waitingForAI = false
    private let quizID: String

    init(quizID: String, isNew: Bool = false) {
        self.quizID = quizID
        _model = State(initialValue: QuizEditorViewModel(quizID: quizID, isNew: isNew))
    }

    // iPad shows the list of questions next to the form.
    private var isSplit: Bool { sizeClass == .regular && !typeSize.isAccessibilitySize }
    private var isOnTop: Bool { router.path.last == .editor(quizID) || router.path.last == .newQuiz(quizID) }
    private var isLocked: Bool { model.isLocked }

    var body: some View {
        Group {
            if model.quiz != nil {
                if isSplit {
                    HStack(spacing: 0) {
                        questionList
                            .frame(width: 320)
                        Divider()
                        editor
                    }
                    .maScreenBackground()
                } else {
                    editor
                }
            } else if model.isLoaded {
                RoomScreen(navigationTitle: "Quiz") {
                    EmptyStateView(icon: "questionmark.folder", title: "Quiz not found",
                                   message: "It may have been deleted. Go back to your quizzes.")
                }
            } else {
                ProgressView("Loading quiz…").frame(maxWidth: .infinity, maxHeight: .infinity).maScreenBackground()
            }
        }
        .task { await model.load() }
        .task(id: isOnTop) {
            guard isOnTop, waitingForAI else { return }
            waitingForAI = false
            await model.reload()
        }
        .alert("Something went wrong", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var editor: some View {
        Form {
            if let quiz = model.quiz, let reason = quiz.status.lockedReason {
                Section {
                    Label(reason, systemImage: "lock.fill")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textWarning)
                    if quiz.status == .published {
                        Button {
                            Task {
                                if let id = await model.newVersion() { router.replaceTop(with: .editor(id)) }
                            }
                        } label: {
                            Label("Edit a new version", systemImage: "square.and.pencil")
                        }
                    }
                }
                .listRowBackground(Color.ma.bgSelected)
            }

            if model.quiz?.revisionOf != nil, !isLocked {
                Section {
                    Label("This is a new version of a published quiz. It replaces the old one once the admin approves it.",
                          systemImage: "arrow.triangle.2.circlepath")
                        .font(MAFont.caption)
                }
                .listRowBackground(Color.ma.bgSelected)
            }

            detailsSection
                .disabled(isLocked)

            if let quiz = model.quiz, let question = model.question {
                // The question buttons stay usable on locked quizzes, so every question can be read.
                if !isSplit {
                    Section {
                        questionPicker(count: quiz.questions.count)
                    }
                    .listRowBackground(Color.ma.bgSurface)
                }
                questionSection(quiz: quiz, question: question)
                    .disabled(isLocked)
                mediaSection(question)
                    .disabled(isLocked)
                if !isLocked {
                    Section {
                        Button { model.addQuestion() } label: { Label("Add question", systemImage: "plus") }
                        if quiz.questions.count > 1 {
                            Button("Delete question", role: .destructive) { model.deleteQuestion() }
                        }
                    }
                    .listRowBackground(Color.ma.bgSurface)
                }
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
        .navigationTitle(isLocked ? "View quiz" : (model.quiz?.status == .draft ? "Edit draft" : "Edit quiz"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if !isLocked {
                    Button {
                        Task {
                            guard await model.saveBeforeAI() else { return }
                            waitingForAI = true
                            router.push(.aiStudio(quizID))
                        }
                    } label: {
                        Label("Generate with AI", systemImage: "sparkles")
                    }
                }
            }
        }
        .sheet(isPresented: $showMedia) {
            QuestionMediaSheet { media in
                model.updateQuestion { $0.media = media }
            }
        }
    }

    private var detailsSection: some View {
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
    }

    private func questionSection(quiz: CreatorQuiz, question: QuizQuestion) -> some View {
        Section("Question \(model.current + 1) of \(quiz.questions.count)") {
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
    }

    private func mediaSection(_ question: QuizQuestion) -> some View {
        Section("Media") {
            if let media = question.media {
                QuestionMediaView(media: media)
                if !isLocked {
                    Button("Remove attachment", role: .destructive) {
                        model.updateQuestion { $0.media = nil }
                    }
                }
            } else if isLocked {
                Text("No attachment")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            } else {
                Button {
                    showMedia = true
                } label: {
                    Label("Add image, audio or video", systemImage: "paperclip")
                }
            }
        }
        .listRowBackground(Color.ma.bgSurface)
    }

    // iPad: every question in a column, so the creator can see what's left to do.
    private var questionList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                RoomSectionHeader(title: "Questions")
                ForEach(Array((model.quiz?.questions ?? []).enumerated()), id: \.element.id) { index, question in
                    questionRow(index: index, question: question)
                }
                if !isLocked {
                    SecondaryButton("Add question", icon: "plus") { model.addQuestion() }
                }
            }
            .padding(MASpacing.page)
        }
    }

    private func questionRow(index: Int, question: QuizQuestion) -> some View {
        let isCurrent = index == model.current
        return Button {
            model.current = index
        } label: {
            HStack(alignment: .top, spacing: MASpacing.sm) {
                Text("\(index + 1)")
                    .font(MAFont.caption.weight(.bold))
                    .frame(width: 28, height: 28)
                    .background(isCurrent ? Color.ma.primary : Color.ma.bgSelected, in: Circle())
                    .foregroundStyle(isCurrent ? Color.ma.textOnPrimary : Color.ma.textPrimary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(question.text.trimmed.isEmpty ? "Empty question" : question.text)
                        .font(MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Label(question.isComplete ? "Complete" : "Needs work",
                          systemImage: question.isComplete ? "checkmark.circle.fill" : "exclamationmark.circle")
                        .font(MAFont.caption)
                        .foregroundStyle(question.isComplete ? Color.ma.textCorrect : Color.ma.textWarning)
                }
                Spacer(minLength: 0)
            }
            .padding(MASpacing.md)
            .background(isCurrent ? Color.ma.bgSelected : Color.ma.bgSurface)
            .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                    .stroke(isCurrent ? Color.ma.primary : Color.ma.borderInk, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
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
                    .foregroundStyle(question.correctIndex == index ? Color.ma.textCorrect : Color.ma.textMuted)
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
                    .foregroundStyle(Color.ma.textCorrect)
            }
            SecondaryButton("Preview quiz", icon: "eye") {
                Task {
                    // Locked quizzes are already saved and can't be saved again.
                    let ready = isLocked ? true : await model.saveDraft()
                    if ready { router.push(.preview(quizID)) }
                }
            }
            if !isLocked {
                AdaptiveStack(spacing: MASpacing.sm) {
                    SecondaryButton(model.isSaving ? "Saving…" : "Save draft", icon: "square.and.arrow.down") {
                        Task { await model.saveDraft() }
                    }
                    PrimaryButton("Submit for review", icon: "paperplane",
                                  isEnabled: (model.quiz?.canSubmit ?? false) && !model.isSaving) {
                        Task { if await model.submit() { router.replaceTop(with: .submitted(quizID)) } }
                    }
                }
                if !(model.quiz?.canSubmit ?? false) {
                    Text("To submit, give the quiz a title and fill in every question, explanation and four different answers.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
        }
    }
}

// MARK: - Media

// Picks a photo, video or audio file and uploads it to Cloudinary.
// A text alternative is always required.
struct QuestionMediaSheet: View {
    let onAttach: (QuestionMedia) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var kind: MediaKind = .image
    @State private var altText = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var showAudioPicker = false
    @State private var uploadedURL: String?
    @State private var isUploading = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            RoomScreen(navigationTitle: "Media") {
                if let uploadedURL {
                    ScreenHeader(contextLabel: "Quiz Creator · Media", title: "Attachment ready")
                    if kind == .image, let url = URL(string: uploadedURL) {
                        AsyncImage(url: url) { image in
                            image.resizable().scaledToFit()
                        } placeholder: {
                            ProgressView()
                        }
                        .frame(maxHeight: 200)
                        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
                        .accessibilityLabel(altText)
                    }
                    InfoNote(text: "\(kind.title) uploaded. Text alternative saved. The attachment will be included in admin review.",
                             icon: "checkmark.circle")
                    PrimaryButton("Back to question", icon: "chevron.left") {
                        onAttach(QuestionMedia(kind: kind, altText: altText.trimmed, url: uploadedURL))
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

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textError)
                    }

                    if isUploading {
                        ProgressView("Uploading…")
                            .frame(maxWidth: .infinity)
                    } else if kind == .audio {
                        PrimaryButton("Choose audio file", icon: "waveform",
                                      isEnabled: !altText.trimmed.isEmpty) { showAudioPicker = true }
                    } else {
                        PhotosPicker(selection: $photoItem, matching: kind == .image ? .images : .videos) {
                            ButtonLabel(title: "Choose \(kind.title.lowercased())", icon: "paperclip")
                        }
                        .buttonStyle(.plain)
                        .disabled(altText.trimmed.isEmpty)
                        .opacity(altText.trimmed.isEmpty ? 0.5 : 1)
                    }
                    if altText.trimmed.isEmpty {
                        Text("A text alternative is required.")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                    }
                    SecondaryButton("Cancel") { dismiss() }
                }
            }
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task { await uploadPhoto(item) }
        }
        .fileImporter(isPresented: $showAudioPicker, allowedContentTypes: [.audio]) { result in
            if case .success(let url) = result {
                Task { await uploadAudio(at: url) }
            }
        }
    }

    private func uploadPhoto(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { return }
            let type = item.supportedContentTypes.first
            await upload(data, fileName: "question.\(type?.preferredFilenameExtension ?? "jpg")",
                         mimeType: type?.preferredMIMEType ?? "image/jpeg")
        } catch {
            errorMessage = "We couldn't read that file. Try another one."
        }
    }

    private func uploadAudio(at url: URL) async {
        // Files from the Files app need permission to be read.
        let allowed = url.startAccessingSecurityScopedResource()
        defer { if allowed { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            errorMessage = "We couldn't read that file. Try another one."
            return
        }
        let type = UTType(filenameExtension: url.pathExtension)
        await upload(data, fileName: url.lastPathComponent, mimeType: type?.preferredMIMEType ?? "audio/mpeg")
    }

    private func upload(_ data: Data, fileName: String, mimeType: String) async {
        isUploading = true
        errorMessage = nil
        defer { isUploading = false }
        do {
            uploadedURL = try await CloudinaryManager.upload(data, fileName: fileName, mimeType: mimeType,
                                                             limitMB: kind.limitMB)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview("Editor · dark") {
    NavigationStack { QuizEditorView(quizID: "cq-extension") }
        .environment(CreatorRouter())
        .preferredColorScheme(.dark)
}

#Preview("Editor · iPad · light") {
    NavigationStack { QuizEditorView(quizID: "cq-extension") }
        .environment(CreatorRouter())
        .preferredColorScheme(.light)
}

#Preview("Published quiz · dark") {
    NavigationStack { QuizEditorView(quizID: "cq-mind-sprint") }
        .environment(CreatorRouter())
        .preferredColorScheme(.dark)
}

#Preview("Media · light") {
    QuestionMediaSheet { _ in }
        .preferredColorScheme(.light)
}
