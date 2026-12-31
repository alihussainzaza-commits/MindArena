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
    @State private var isLeaving = false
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
                ConnectionLostView(model: model, attempt: attempt, onLeave: { isLeaving = true })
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
        .leaveGameSheet(isPresented: $isLeaving, isActive: !model.isFinished && model.connection != .expired,
                        title: "Leave the game?",
                        message: LeaveGameSheet.liveRoomMessage(isLive: model.isHostDriven), onLeave: leave)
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
        // Live rooms only: says when another player drops or comes back.
        .safeAreaInset(edge: .top, spacing: 0) {
            if model.isHostDriven { ConnectionBanner(notice: model.link?.connectionNotice) }
        }
    }

    private var questionContent: some View {
        RoomScreen(navigationTitle: model.room.name, spacing: MASpacing.lg) {
            QuestionHeader(index: min(model.index, max(model.questions.count, 1) - 1), count: max(model.questions.count, 1),
                           score: model.score, secondsLeft: model.hasTimer ? model.timeLeft : nil,
                           totalSeconds: model.timerSeconds, isStopped: model.isFrozen || model.phase != .choosing)
                .id(AnswerMoments.topID)

            if model.isHostAway {
                InfoNote(text: "Host offline. Waiting \(model.link?.hostSecondsLeft ?? 0) seconds.",
                         icon: "wifi.exclamationmark", tint: Color.ma.textWarning)
            } else if model.isHostGone {
                InfoNote(text: "The host didn't return in 45 seconds. Your points are saved.",
                         icon: "flag.checkered", tint: Color.ma.textWarning)
            } else if model.isPaused {
                InfoNote(text: "Paused. Your answers are saved.",
                         icon: "pause.circle.fill", tint: Color.ma.textWarning)
            }

            if let question = model.question {
                QuestionCard(question: question, label: "\(question.category.name) · \(question.difficulty.title)")

                AnswerGrid(question: question,
                           state: { model.phase.state(of: $0, selected: model.selected, correct: question.correctIndex) },
                           onSelect: { model.tap($0) })

                VStack(alignment: .leading, spacing: MASpacing.lg) { feedback(for: question) }
                    .id(AnswerMoments.feedbackID)
            } else {
                LoadingView(text: model.questionsFailed ? "Couldn't load. Trying again…" : "Loading…")
            }
        }
    }

    // MARK: Feedback under the answers

    @ViewBuilder
    private func feedback(for question: LiveQuestion) -> some View {
        switch model.phase {
        case .choosing:
            VStack(spacing: MASpacing.sm) {
                AnswerHint(hasPick: model.selected != nil && !model.isFrozen)
                if model.isHostDriven {
                    Text("\(model.answeredCount) of \(model.totalPlayers) answered")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
                if model.hasTimer { InfoNote(text: "Faster answers score more.", icon: "bolt") }
            }
        case .locked(let choice, let points):
            AnswerFeedbackCard(outcome: choice == question.correctIndex ? .correct(points: points) : .wrong,
                               question: question) { totalScore }
            nextButton
        case .timedOut:
            AnswerFeedbackCard(outcome: .timedOut(message: model.answerWasLate
                                                  ? "Too late, 0 points."
                                                  : "No answer, 0 points."),
                               question: question) { totalScore }
            nextButton
        }
    }

    private var totalScore: some View {
        HStack {
            Text("Score")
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
            Label("Waiting for the host…", systemImage: "hourglass")
                .font(MAFont.caption.weight(.medium))
                .foregroundStyle(Color.ma.textMuted)
                .symbolEffect(.pulse, isActive: !reduceMotion)
                .frame(maxWidth: .infinity)
        } else if model.isLastQuestion || model.isFinished {
            finishButton()
        } else {
            PrimaryButton("Next", icon: "arrow.right") { model.nextQuestion() }
        }
    }
}

// One of the A–D answers. Each state has its own icon so it doesn't rely on colour.
struct AnswerOptionButton: View {
    enum OptionState { case idle, selected, correct, wrong, locked }

    let letter: String
    let text: String
    let state: OptionState
    // In the 2x2 grid the letter is above the text.
    var isTile = false
    // VoiceOver hint on the picked answer. The quiz creator preview leaves it out.
    var selectedHint: String?
    let action: () -> Void

    @ReducedMotion private var reduceMotion
    // Goes up when this answer turns out wrong (shake) or right (bounce).
    @State private var shakes = 0
    @State private var bounces = 0

    var body: some View {
        Button(action: action) {
            Group {
                if isTile {
                    VStack(alignment: .leading, spacing: MASpacing.md) {
                        HStack {
                            letterBox
                            Spacer()
                            stateIcon
                        }
                        Spacer(minLength: 0)
                        words
                    }
                    .frame(maxWidth: .infinity, minHeight: 74, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    HStack(spacing: MASpacing.md) {
                        letterBox
                        words
                        Spacer(minLength: 0)
                        stateIcon
                    }
                    .frame(minHeight: 40)
                }
            }
            .padding(MASpacing.md)
            .modifier(CardSurface(fill: fill, radius: MARadius.md, edge: edge, outline: isFilled ? tint : nil))
        }
        .buttonStyle(.pressable)
        .disabled(state != .idle && state != .selected)
        .opacity(state == .locked ? 0.55 : 1)
        .motion(.spring(duration: 0.3, bounce: 0.3), value: state)
        .keyframeAnimator(initialValue: CGFloat.zero, trigger: shakes) { view, x in
            view.offset(x: x)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(-7, duration: 0.07)
                LinearKeyframe(7, duration: 0.09)
                LinearKeyframe(-4, duration: 0.08)
                LinearKeyframe(0, duration: 0.07)
            }
        }
        .keyframeAnimator(initialValue: 1.0, trigger: bounces) { view, scale in
            view.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack {
                SpringKeyframe(1.06, duration: 0.14)
                SpringKeyframe(1, duration: 0.3)
            }
        }
        .onChange(of: state) { _, new in
            guard !reduceMotion else { return }
            if new == .wrong { shakes += 1 }
            if new == .correct { bounces += 1 }
        }
        .accessibilityLabel("\(letter). \(text)")
        .accessibilityValue(accessibilityState)
        .accessibilityAddTraits(state == .selected ? .isSelected : [])
        .accessibilityHint(state == .selected ? (selectedHint ?? "") : "")
    }

    private var letterBox: some View {
        Text(letter)
            .font(MAFont.section)
            .frame(width: 34, height: 34)
            .background(isFilled ? tint : Color.ma.bgHighlight, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .foregroundStyle(isFilled ? Color.ma.textOnPrimary : Color.ma.textPrimary)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text)
                .font(MAFont.section)
                .foregroundStyle(Color.ma.textPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            if state == .wrong {
                Text("Your answer")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textPrimary)
            }
        }
    }

    @ViewBuilder
    private var stateIcon: some View {
        if let icon {
            Image(systemName: icon)
                .font(.title3.weight(.bold))
                .foregroundStyle(iconColor)
        }
    }

    // Picked, right and wrong answers are coloured in, the others stay plain.
    private var isFilled: Bool { state == .selected || state == .correct || state == .wrong }

    private var icon: String? {
        switch state {
        case .selected: "checkmark"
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

    // Dark enough to see on the light tints.
    private var iconColor: Color {
        switch state {
        case .correct: Color.ma.textCorrect
        case .wrong: Color.ma.textError
        default: Color.ma.textAccent
        }
    }

    private var fill: Color {
        switch state {
        case .idle, .locked: Color.ma.bgSurface
        case .selected: Color.ma.primaryTint
        case .correct: Color.ma.correctTint
        case .wrong: Color.ma.wrongTint
        }
    }

    private var edge: Color {
        switch state {
        case .idle, .locked: Color.ma.edge
        case .selected: Color.ma.primaryEdge
        case .correct: Color.ma.correctEdge
        case .wrong: Color.ma.wrongEdge
        }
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
