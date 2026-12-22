//
//  TimedQuestionView.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import SwiftUI

// The live question screen. The finish button is passed in so rooms and
// tournaments can each decide where the match summary goes.
struct TimedQuestionView<FinishButton: View>: View {
    @State private var model: TimedQuestionViewModel
    let onLeave: () -> Void
    @ViewBuilder let finishButton: () -> FinishButton

    init(room: GameRoom, link: RoomMatchLink? = nil, onLeave: @escaping () -> Void,
         @ViewBuilder finishButton: @escaping () -> FinishButton) {
        _model = State(initialValue: TimedQuestionViewModel(room: room, link: link))
        self.onLeave = onLeave
        self.finishButton = finishButton
    }

    var body: some View {
        Group {
            switch model.connection {
            case .online:
                questionScreen
            case .reconnecting(let attempt):
                ConnectionLostView(model: model, attempt: attempt, onLeave: leave)
            case .rejoined:
                RejoinedView(model: model)
            case .expired:
                ReconnectTimeoutView(score: model.score, onLeave: leave)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar {
            // Live rooms use the real connection, so the test menu is only for sample matches.
            if !model.isHostDriven {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Simulate connection drop", systemImage: "wifi.slash") {
                            model.simulateConnectionDrop()
                        }
                        Button("Simulate long outage", systemImage: "wifi.exclamationmark") {
                            model.simulateConnectionDrop(long: true)
                        }
                    } label: {
                        Label("Connection options", systemImage: "wifi")
                    }
                    .disabled(model.connection != .online)
                }
            }
        }
        .task { await model.load() }
        .task { await model.run() }
        .onDisappear { model.stopPresence() }
    }

    private func leave() {
        model.leave()
        onLeave()
    }

    private var questionScreen: some View {
        RoomScreen(navigationTitle: model.room.name) {
            ScreenHeader(contextLabel: "Player · \(model.room.name)",
                         title: "Question \(min(model.index + 1, max(model.questions.count, 1))) of \(max(model.questions.count, 1))")

            AdaptiveStack {
                MetricTile(value: "\(model.timeLeft)s", label: "Time left", icon: "clock")
                MetricTile(value: model.score.formatted(), label: "Your score", icon: "star")
            }

            ProgressBarView(value: model.progress)

            if model.isHostAway {
                InfoNote(text: "The host lost connection. The game is paused for up to \(model.link?.hostSecondsLeft ?? 0) seconds while they reconnect.",
                         icon: "wifi.exclamationmark", tint: Color.ma.textWarning)
            } else if model.isHostGone {
                InfoNote(text: "The host didn't come back in 45 seconds, so the game has ended. Your points are kept.",
                         icon: "flag.checkered", tint: Color.ma.textWarning)
            } else if model.isPaused {
                InfoNote(text: "The host paused the game. The timer is frozen and your answers are kept.",
                         icon: "pause.circle.fill", tint: Color.ma.textWarning)
            }

            if let question = model.question {
                QuestionCard(question: question)

                VStack(spacing: MASpacing.sm) {
                    ForEach(question.options.indices, id: \.self) { choice in
                        AnswerOptionButton(letter: LiveQuestion.letters[choice],
                                           text: question.options[choice],
                                           state: optionState(choice, question: question)) {
                            model.select(choice)
                        }
                    }
                }

                feedback(for: question)
            } else {
                ProgressView("Loading questions…")
                    .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: Feedback under the answers

    @ViewBuilder
    private func feedback(for question: LiveQuestion) -> some View {
        switch model.phase {
        case .choosing:
            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Submit answer", icon: "checkmark", isEnabled: model.selected != nil && !model.isFrozen) {
                    model.submit()
                }
                Text(model.selected == nil ? "Choose an answer to continue" : "\(model.answeredCount) of \(model.totalPlayers) players answered")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                InfoNote(text: "\(model.timerSeconds) seconds per question · Correct + speed bonus. Progress saves after every submitted answer.",
                         icon: "bolt")
            }
        case .locked(let choice, let points):
            resultCard(isCorrect: choice == question.correctIndex, points: points, question: question)
            nextButton
        case .timedOut:
            CardView(fill: Color.ma.bgSurface) {
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Label("Time's up", systemImage: "clock.badge.xmark")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textWarning)
                    Text(model.answerWasLate
                         ? "Your answer reached the server after time ran out, so it was locked out and scores 0. Correct answer: \(question.correctLetter)."
                         : "No answer was submitted, so this question scores 0. Correct answer: \(question.correctLetter).")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            .accessibilityElement(children: .combine)
            nextButton
        }
    }

    private func resultCard(isCorrect: Bool, points: Int, question: LiveQuestion) -> some View {
        CardView(fill: Color.ma.bgSurface) {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Text("Answer locked")
                    .font(MAFont.contextLabel)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.ma.textMuted)
                Label(isCorrect ? "Correct! +\(points) points" : "Not quite · Correct answer: \(question.correctLetter)",
                      systemImage: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(MAFont.section)
                    .foregroundStyle(isCorrect ? Color.ma.correct : Color.ma.wrong)
                Text("Why this is right: \(question.explanation)")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textPrimary)
                Text("Total score: \(model.score.formatted())")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(Color.ma.textMuted)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var nextButton: some View {
        if model.isHostDriven && !model.isFinished {
            // In a live room the host starts the next question for everyone.
            Label("Waiting for the host to start the next question…", systemImage: "hourglass")
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
        } else if model.isLastQuestion || model.isFinished {
            finishButton()
        } else {
            PrimaryButton("Next question", icon: "arrow.right") { model.nextQuestion() }
        }
    }

    private func optionState(_ choice: Int, question: LiveQuestion) -> AnswerOptionButton.OptionState {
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

// The question text with its category.
private struct QuestionCard: View {
    let question: LiveQuestion

    private var categoryName: String {
        SeedData.categories.first { $0.token == question.category }?.name ?? ""
    }

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Text("\(categoryName) · \(question.difficulty.title)")
                    .font(MAFont.contextLabel)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.ma.textMuted)
                Text(question.text)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.ma.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// One of the A–D answers. Each state has its own icon so it doesn't rely on colour.
struct AnswerOptionButton: View {
    enum OptionState { case idle, selected, correct, wrong, locked }

    let letter: String
    let text: String
    let state: OptionState
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: MASpacing.md) {
                Text(letter)
                    .font(.headline)
                    .frame(width: 32, height: 32)
                    .background(letterBackground)
                    .foregroundStyle(state == .selected ? Color.ma.textOnPrimary : Color.ma.textPrimary)
                    .clipShape(Circle())
                Text(text)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(state == .locked ? Color.ma.textMuted : Color.ma.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer()
                if let icon {
                    Image(systemName: icon)
                        .foregroundStyle(iconColor)
                }
            }
            .padding(MASpacing.md)
            .frame(minHeight: MASize.input)
            .background(state == .selected ? Color.ma.bgSelected : Color.ma.bgSurface)
            .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                    .stroke(borderColor, lineWidth: state == .idle || state == .locked ? 1 : 2)
            )
        }
        .buttonStyle(.plain)
        .disabled(state != .idle && state != .selected)
        .accessibilityLabel("\(letter). \(text)")
        .accessibilityValue(accessibilityState)
        .accessibilityAddTraits(state == .selected ? .isSelected : [])
    }

    private var icon: String? {
        switch state {
        case .selected: "largecircle.fill.circle"
        case .correct: "checkmark.circle.fill"
        case .wrong: "xmark.circle.fill"
        case .idle, .locked: nil
        }
    }

    private var iconColor: Color {
        switch state {
        case .correct: Color.ma.correct
        case .wrong: Color.ma.wrong
        default: Color.ma.primary
        }
    }

    private var borderColor: Color {
        switch state {
        case .selected: Color.ma.primary
        case .correct: Color.ma.correct
        case .wrong: Color.ma.wrong
        case .idle, .locked: Color.ma.borderInk
        }
    }

    private var letterBackground: Color {
        state == .selected ? Color.ma.primary : Color.ma.bgSelected
    }

    private var accessibilityState: String {
        switch state {
        case .idle: ""
        case .selected: "Selected"
        case .correct: "Correct answer"
        case .wrong: "Your answer, incorrect"
        case .locked: "Locked"
        }
    }
}

#Preview("Timed question · dark") {
    NavigationStack {
        TimedQuestionView(room: SeedData.rooms[0], onLeave: {}) {
            PrimaryButton("Continue to match summary") {}
        }
    }
    .preferredColorScheme(.dark)
}

#Preview("Timed question · light") {
    NavigationStack {
        TimedQuestionView(room: SeedData.rooms[0], onLeave: {}) {
            PrimaryButton("Continue to match summary") {}
        }
    }
    .preferredColorScheme(.light)
}
