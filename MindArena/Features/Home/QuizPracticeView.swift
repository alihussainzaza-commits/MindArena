//
//  QuizPracticeView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 24/12/2026.
//

import SwiftUI

// A quiz played alone, opened from the Reasoning and General knowledge categories.
struct QuizPracticeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var model: QuizPracticeViewModel

    init(quiz: QuizSummary, difficulty: Difficulty, service: QuizPracticeServiceProtocol? = nil) {
        _model = State(initialValue: QuizPracticeViewModel(quiz: quiz, difficulty: difficulty, service: service))
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: MASpacing.lg) {
                    if let result = model.result {
                        QuizPracticeResultView(result: result,
                                               onPlayAgain: { model.restart() },
                                               onDone: { dismiss() })
                    } else if let question = model.question {
                        game(question)
                    } else if model.isLoading {
                        ProgressView("Loading questions…")
                            .frame(maxWidth: .infinity, minHeight: 240)
                    } else {
                        loadFailed
                    }
                }
                .padding(.horizontal, MASpacing.page)
                .padding(.vertical, MASpacing.lg)
                .frame(maxWidth: MASpacing.readableWidth)
                .frame(maxWidth: .infinity)
            }
            .modifier(AnswerMoments(phase: model.phase, selected: model.selected,
                                    correctIndex: model.question?.correctIndex, scroll: proxy))
        }
        .maScreenBackground()
        .navigationTitle(model.quiz.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load() }
        .task { await model.run() }
        .onChange(of: model.result) { _, result in
            if let result { session.addXP(result.xp) }
        }
    }

    private var loadFailed: some View {
        VStack(spacing: MASpacing.lg) {
            EmptyStateView(icon: "wifi.exclamationmark", title: "Couldn't load the questions",
                           message: "Check your connection and try again.")
            PrimaryButton("Try again", icon: "arrow.clockwise") {
                Task { await model.load() }
            }
        }
    }

    @ViewBuilder
    private func game(_ question: LiveQuestion) -> some View {
        ScreenHeader(contextLabel: "Practice · \(model.difficulty.title)",
                     title: "Question \(model.index + 1) of \(model.questions.count)")
            .id(AnswerMoments.topID)

        HStack(spacing: MASpacing.md) {
            MetricTile(value: model.hasTimer ? "\(model.timeLeft)s" : "–",
                       label: model.hasTimer ? "Time left" : "No timer", icon: "clock")
            MetricTile(value: model.score.formatted(), label: "Your score", icon: "star")
        }

        ProgressBarView(value: model.progress)

        CardView {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Text(question.text)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.ma.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let media = question.media {
                    QuestionMediaView(media: media, showsDetails: false)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        VStack(spacing: MASpacing.sm) {
            ForEach(question.options.indices, id: \.self) { choice in
                AnswerOptionButton(letter: LiveQuestion.letters[choice],
                                   text: question.options[choice],
                                   state: state(of: choice, in: question)) {
                    model.select(choice)
                }
            }
        }

        VStack(alignment: .leading, spacing: MASpacing.lg) {
            switch model.phase {
            case .choosing:
                PrimaryButton("Submit answer", icon: "checkmark", isEnabled: model.selected != nil) {
                    model.submit()
                }
            case .locked(let choice, let points):
                AnswerFeedbackCard(outcome: choice == question.correctIndex ? .correct(points: points) : .wrong,
                                   question: question) { EmptyView() }
                nextButton
            case .timedOut:
                AnswerFeedbackCard(outcome: .timedOut(message: "No answer was sent, so this one scores 0."),
                                   question: question) { EmptyView() }
                nextButton
            }
        }
        .id(AnswerMoments.feedbackID)
    }

    private var nextButton: some View {
        PrimaryButton(model.isLastQuestion ? (model.isSaving ? "Saving…" : "See results") : "Next question",
                      icon: "arrow.right", isEnabled: !model.isSaving) {
            Task { await model.next() }
        }
    }

    private func state(of choice: Int, in question: LiveQuestion) -> AnswerOptionButton.OptionState {
        switch model.phase {
        case .choosing:
            return model.selected == choice ? .selected : .idle
        case .locked(let picked, _):
            if choice == question.correctIndex { return .correct }
            return choice == picked ? .wrong : .locked
        case .timedOut:
            return choice == question.correctIndex ? .correct : .locked
        }
    }
}

// Score and xp at the end of a practice quiz.
struct QuizPracticeResultView: View {
    let result: QuizPracticeResult
    var onPlayAgain: () -> Void
    var onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.lg) {
            ScreenHeader(contextLabel: "\(result.quiz.title) · \(result.difficulty.title)",
                         title: result.isPerfect ? "Perfect round!" : "Quiz complete",
                         subtitle: "You got \(result.correct) of \(result.total) right.")
            LevelUpCard()
            HStack(spacing: MASpacing.md) {
                MetricTile(value: result.points.formatted(), label: "Points", icon: "star")
                MetricTile(value: "+\(result.xp)", label: "Practice XP", icon: "bolt")
            }
            InfoNote(text: "Practice XP doesn't change your multiplayer rank.")
            PrimaryButton("Play again", icon: "arrow.clockwise", action: onPlayAgain)
            SecondaryButton("Done", action: onDone)
        }
        .onAppear { SoundPlayer.shared.play(.finished) }
    }
}

#Preview("Practice quiz · dark") {
    NavigationStack {
        QuizPracticeView(quiz: SeedData.quizzes[0], difficulty: .medium, service: MockQuizPracticeService())
    }
    .environment(SessionStore())
    .preferredColorScheme(.dark)
}

#Preview("Practice quiz · light") {
    NavigationStack {
        QuizPracticeView(quiz: SeedData.quizzes[0], difficulty: .medium, service: MockQuizPracticeService())
    }
    .environment(SessionStore())
    .preferredColorScheme(.light)
}

#Preview("Results · light") {
    QuizPracticeResultView(result: QuizPracticeResult(id: "1", quiz: SeedData.quizzes[0], difficulty: .hard,
                                                      points: 3_900, correct: 7, total: 10, quickCorrect: 6),
                           onPlayAgain: {}, onDone: {})
        .padding(MASpacing.page)
        .maScreenBackground()
        .preferredColorScheme(.light)
}
