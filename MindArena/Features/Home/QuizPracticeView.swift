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
                        LoadingView()
                            .frame(maxWidth: .infinity, minHeight: 240)
                    } else {
                        loadFailed
                    }
                }
                .padding(.horizontal, MASpacing.page)
                .padding(.top, MASpacing.xs)
                .padding(.bottom, MASpacing.xl)
                .frame(maxWidth: MASpacing.readableWidth)
                .frame(maxWidth: .infinity)
            }
            .modifier(AnswerMoments(phase: model.phase, selected: model.selected,
                                    correctIndex: model.question?.correctIndex, scroll: proxy))
        }
        .maScreenBackground()
        .screenTitle(model.quiz.title)
        // The back button asks first while the quiz is running.
        .asksBeforeGoingBack(isActive: model.result == nil && model.question != nil,
                             title: "Leave the quiz?", message: "This quiz won't be saved.")
        .task { await model.load() }
        .task { await model.run() }
        .onChange(of: model.result) { _, result in
            if let result { session.addXP(result.xp) }
        }
    }

    private var loadFailed: some View {
        VStack(spacing: MASpacing.lg) {
            EmptyStateView(icon: "wifi.exclamationmark", title: "Couldn't load the questions",
                           message: "Check your connection.")
            PrimaryButton("Try again", icon: "arrow.clockwise") {
                Task { await model.load() }
            }
        }
    }

    @ViewBuilder
    private func game(_ question: LiveQuestion) -> some View {
        QuestionHeader(label: model.difficulty.title, index: model.index, count: model.questions.count, score: model.score,
                       secondsLeft: model.hasTimer ? model.timeLeft : nil, totalSeconds: model.secondsPerQuestion,
                       isStopped: model.phase != .choosing)
            .id(AnswerMoments.topID)

        QuestionCard(question: question)

        AnswerGrid(question: question,
                   state: { model.phase.state(of: $0, selected: model.selected, correct: question.correctIndex) },
                   onSelect: { model.select($0) })

        VStack(alignment: .leading, spacing: MASpacing.lg) {
            switch model.phase {
            case .choosing:
                PrimaryButton("Submit", icon: "checkmark", isEnabled: model.selected != nil) {
                    model.submit()
                }
            case .locked(let choice, let points):
                AnswerFeedbackCard(outcome: choice == question.correctIndex ? .correct(points: points) : .wrong,
                                   question: question) { EmptyView() }
                nextButton
            case .timedOut:
                AnswerFeedbackCard(outcome: .timedOut(message: "No answer, 0 points."),
                                   question: question) { EmptyView() }
                nextButton
            }
        }
        .id(AnswerMoments.feedbackID)
    }

    private var nextButton: some View {
        PrimaryButton(model.isLastQuestion ? (model.isSaving ? "Saving…" : "Results") : "Next",
                      icon: "arrow.right", isEnabled: !model.isSaving) {
            Task { await model.next() }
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
            ScreenHeader(title: result.isPerfect ? "Perfect!" : "Well done!", subtitle: "\(result.correct) of \(result.total) right") {
                Group {
                    if result.isPerfect {
                        AtlasReaction(outcome: .won, size: 120)
                    } else {
                        AtlasActor(act: .happyLook, actID: 1, size: 120, showsBubble: false)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            LevelUpCard()
            HStack(spacing: MASpacing.md) {
                MetricTile(count: result.points, label: "Points", icon: "star")
                MetricTile(count: result.xp, sign: "+", label: "XP", icon: "bolt")
            }
            InfoNote(text: "Rank unchanged")
            PrimaryButton("Play again", icon: "arrow.clockwise", action: onPlayAgain)
            SecondaryButton("Done", action: onDone)
        }
        .onAppear { SoundPlayer.shared.play(.finished) }
        // Practice can't be lost, so there's only confetti for a perfect game.
        .overlay(alignment: .top) {
            if result.isPerfect { ResultEffect(outcome: .won).frame(height: 700) }
        }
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
