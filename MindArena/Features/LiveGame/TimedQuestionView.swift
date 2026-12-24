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
    @ReducedMotion private var reduceMotion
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
        .onDisappear { model.leave() }
    }

    private func leave() {
        model.leave()
        onLeave()
    }

    private var questionScreen: some View {
        ScrollViewReader { proxy in
            questionContent
                .modifier(AnswerMoments(phase: model.phase, selected: model.selected,
                                        correctIndex: model.question?.correctIndex, scroll: proxy))
        }
    }

    private var questionContent: some View {
        RoomScreen(navigationTitle: model.room.name) {
            ScreenHeader(contextLabel: "Player · \(model.room.name)",
                         title: "Question \(min(model.index + 1, max(model.questions.count, 1))) of \(max(model.questions.count, 1))")
                .id(AnswerMoments.topID)

            AdaptiveStack {
                MetricTile(value: model.hasTimer ? "\(model.timeLeft)s" : "–", label: model.hasTimer ? "Time left" : "No timer", icon: "clock")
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

                VStack(alignment: .leading, spacing: MASpacing.lg) { feedback(for: question) }
                    .id(AnswerMoments.feedbackID)
            } else {
                ProgressView(model.questionsFailed ? "The questions couldn't be loaded. Trying again…" : "Loading questions…")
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
                InfoNote(text: "\(model.hasTimer ? "\(model.timerSeconds) seconds per question" : "No time limit") · Correct + speed bonus. Progress saves after every submitted answer.",
                         icon: "bolt")
            }
        case .locked(let choice, let points):
            AnswerFeedbackCard(outcome: choice == question.correctIndex ? .correct(points: points) : .wrong,
                               question: question) { totalScore }
            nextButton
        case .timedOut:
            AnswerFeedbackCard(outcome: .timedOut(message: model.answerWasLate
                                                  ? "Your answer arrived after time ran out, so it scores 0."
                                                  : "No answer was sent, so this one scores 0."),
                               question: question) { totalScore }
            nextButton
        }
    }

    private var totalScore: some View {
        HStack {
            Text("Total score")
                .foregroundStyle(Color.ma.textMuted)
            Spacer()
            Text(model.score.formatted())
                .fontWeight(.bold)
                .monospacedDigit()
                .foregroundStyle(Color.ma.textPrimary)
        }
        .font(MAFont.body)
    }

    @ViewBuilder
    private var nextButton: some View {
        if model.isHostDriven && !model.isFinished {
            // In a live room the host starts the next question for everyone.
            Label("Waiting for the host to start the next question…", systemImage: "hourglass")
                .font(MAFont.caption.weight(.medium))
                .foregroundStyle(Color.ma.textMuted)
                .symbolEffect(.pulse, isActive: !reduceMotion)
                .frame(maxWidth: .infinity)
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
                if let media = question.media {
                    QuestionMediaView(media: media, showsDetails: false)
                }
            }
        }
        .accessibilityElement(children: question.media == nil ? .combine : .contain)
    }
}

// One of the A–D answers. Each state has its own icon so it doesn't rely on colour.
struct AnswerOptionButton: View {
    enum OptionState { case idle, selected, correct, wrong, locked }

    let letter: String
    let text: String
    let state: OptionState
    let action: () -> Void

    @ReducedMotion private var reduceMotion
    // Goes up when this answer turns out wrong, which starts the shake.
    @State private var shakes = 0

    var body: some View {
        Button(action: action) {
            HStack(spacing: MASpacing.md) {
                Text(letter)
                    .font(.headline)
                    .frame(width: 34, height: 34)
                    .background(letterBackground, in: Circle())
                    .foregroundStyle(isFilled ? Color.ma.textOnPrimary : Color.ma.textPrimary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(text)
                        .font(isFilled ? MAFont.rowTitle.weight(.semibold) : MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textPrimary)
                        .multilineTextAlignment(.leading)
                    if state == .wrong {
                        Text("Your answer")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                    }
                }
                Spacer()
                if let icon {
                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundStyle(tint)
                        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                }
            }
            .padding(MASpacing.md)
            .frame(minHeight: MASize.input)
            .background(isFilled ? tint.opacity(0.16) : Color.clear)
            .background(Color.ma.bgSurface)
            .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                    .stroke(isFilled ? tint : Color.ma.borderInk, lineWidth: isFilled ? 2 : 1)
            )
        }
        .buttonStyle(AnswerPressStyle())
        .disabled(state != .idle && state != .selected)
        .opacity(state == .locked ? 0.55 : 1)
        .scaleEffect(!reduceMotion && (state == .selected || state == .correct) ? 1.02 : 1)
        .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.4), value: state)
        .keyframeAnimator(initialValue: CGFloat.zero, trigger: shakes) { view, x in
            view.offset(x: x)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(-8, duration: 0.07)
                LinearKeyframe(8, duration: 0.09)
                LinearKeyframe(-5, duration: 0.08)
                LinearKeyframe(0, duration: 0.07)
            }
        }
        .onChange(of: state) { _, new in
            if new == .wrong && !reduceMotion { shakes += 1 }
        }
        .accessibilityLabel("\(letter). \(text)")
        .accessibilityValue(accessibilityState)
        .accessibilityAddTraits(state == .selected ? .isSelected : [])
    }

    // Picked, right and wrong answers are coloured in, the others stay plain.
    private var isFilled: Bool { state == .selected || state == .correct || state == .wrong }

    private var icon: String? {
        switch state {
        case .selected: "largecircle.fill.circle"
        case .correct: "checkmark.circle.fill"
        case .wrong: "xmark.circle.fill"
        case .idle, .locked: nil
        }
    }

    private var tint: Color {
        switch state {
        case .correct: Color.ma.correct
        case .wrong: Color.ma.wrong
        default: Color.ma.primary
        }
    }

    private var letterBackground: Color {
        isFilled ? tint : Color.ma.bgSelected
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

// Answers sink a little while they're being pressed.
private struct AnswerPressStyle: ButtonStyle {
    @ReducedMotion private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// Vibrates when an answer is picked, and again with a sound when the result shows,
// and scrolls down to the feedback so it isn't hidden under the answers.
struct AnswerMoments: ViewModifier {
    static let feedbackID = "feedback"
    static let topID = "top"

    let phase: AnswerPhase
    let selected: Int?
    let correctIndex: Int?
    let scroll: ScrollViewProxy
    @ReducedMotion private var reduceMotion

    func body(content: Content) -> some View {
        content
            .sensoryFeedback(trigger: selected) { _, new in new == nil ? nil : .selection }
            .sensoryFeedback(trigger: phase) { _, new in
                switch new {
                case .choosing: nil
                case .locked(let choice, _): choice == correctIndex ? .success : .error
                case .timedOut: .warning
                }
            }
            .onChange(of: phase) { _, new in
                playSound(for: new)
                let isNewQuestion = new == .choosing
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.4)) {
                    scroll.scrollTo(isNewQuestion ? Self.topID : Self.feedbackID,
                                    anchor: isNewQuestion ? .top : .bottom)
                }
            }
    }

    private func playSound(for phase: AnswerPhase) {
        switch phase {
        case .choosing: break
        case .locked(let choice, _): SoundPlayer.shared.play(choice == correctIndex ? .correct : .wrong)
        case .timedOut: SoundPlayer.shared.play(.timeUp)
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
