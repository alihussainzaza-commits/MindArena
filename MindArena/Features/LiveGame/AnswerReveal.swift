//
//  AnswerReveal.swift
//  MindArena
//
//  Created by Mohamed Naeem Marhoon on 31/12/2026.
//

import SwiftUI

// When the question is over, the answers that don't matter fade away, the player's answer and
// the right one move up under the question, and the result card takes the free space.
// Used by every question screen: Atlas, solo quizzes, live rooms and tournaments.

// All the timings in one place, in seconds after the answer is confirmed.
enum RevealTiming {
    static let fadeStart = 0.25
    static let fadeDuration = 0.2
    static let fadeStagger = 0.04
    static let fadeScale = 0.92
    static let moveStart = 0.35
    static let move = Animation.spring(duration: 0.45, bounce: 0.18)
    static let cardStart = 0.5
    static let card = Animation.spring(duration: 0.45, bounce: 0.2)
    static let cardRise: CGFloat = 24
    static let partStagger = 0.08
    static let nextStart = 0.85
    static let next = Animation.easeOut(duration: 0.2)
    // Going to the next question.
    static let nextQuestion = Animation.easeInOut(duration: 0.45)
    static let nextQuestionDrop: CGFloat = 12
    // Reduce Motion: only a fade.
    static let reducedFade = Animation.easeOut(duration: 0.2)
}

// Where the reveal is. Only visual: the answer and points are already saved by then.
enum RevealStage: Int, Comparable {
    case choosing, revealed, moved, shown, done

    static func < (lhs: RevealStage, rhs: RevealStage) -> Bool { lhs.rawValue < rhs.rawValue }
}

// The stage with the question it belongs to, so the old question fading out can't change the new one.
struct RevealState: Equatable {
    var questionID = ""
    var stage = RevealStage.choosing

    func stage(for id: String) -> RevealStage { questionID == id ? stage : .choosing }
}

extension AnswerPhase {
    // The answers still shown once the question is over:
    // wrong = the player's answer and the right one, right = theirs, time's up = the right one.
    func keptAnswers(correct: Int) -> [Int] {
        switch self {
        case .choosing: []
        case .locked(let choice, _): choice == correct ? [correct] : [choice, correct]
        case .timedOut: [correct]
        }
    }

    func outcome(correct: Int, timedOutMessage: String) -> AnswerOutcome? {
        switch self {
        case .choosing: nil
        case .locked(let choice, let points): choice == correct ? .correct(points: points) : .wrong
        case .timedOut: .timedOut(message: timedOutMessage)
        }
    }
}

// The question card and the answers. A new question fades in while the old one drops away.
struct QuestionStage<Footer: View>: View {
    let question: LiveQuestion
    var label: String?
    let phase: AnswerPhase
    let selected: Int?
    var timedOutMessage = "No answer, 0 points."
    @Binding var reveal: RevealState
    let onTap: (Int) -> Void
    @ViewBuilder var footer: () -> Footer

    @ReducedMotion private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: MASpacing.md) {
                QuestionCard(question: question, label: label)
                AnswerBoard(question: question, phase: phase, selected: selected, timedOutMessage: timedOutMessage,
                            reveal: $reveal, onTap: onTap, footer: footer)
            }
            .id(question.id)
            .transition(reduceMotion ? .opacity
                        : .asymmetric(insertion: .opacity,
                                      removal: .opacity.combined(with: .offset(y: RevealTiming.nextQuestionDrop))))
        }
        .animation(reduceMotion ? RevealTiming.reducedFade : RevealTiming.nextQuestion, value: question.id)
    }
}

// The four answers, then the result card in the space they leave.
struct AnswerBoard<Footer: View>: View {
    let question: LiveQuestion
    let phase: AnswerPhase
    let selected: Int?
    var timedOutMessage = "No answer, 0 points."
    @Binding var reveal: RevealState
    let onTap: (Int) -> Void
    @ViewBuilder var footer: () -> Footer

    @ReducedMotion private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @State private var task: Task<Void, Never>?
    // Taps in the first 0.3 s of a new question are ignored.
    @State private var shownAt = Date.now

    private var stage: RevealStage { reveal.stage(for: question.id) }
    private var kept: [Int] { phase.keptAnswers(correct: question.correctIndex) }
    private var usesTiles: Bool { AnswerGrid.usesTiles(question, typeSize: typeSize) }

    var body: some View {
        // With Reduce Motion the before and after simply fade into each other.
        ZStack(alignment: .top) {
            content
                .id(reduceMotion ? stage >= .moved : false)
                .transition(.opacity)
        }
        .onAppear {
            shownAt = .now
            set(phase == .choosing ? .choosing : .done, force: true)
        }
        .onChange(of: phase) { old, new in
            if new == .choosing {
                task?.cancel()
                set(.choosing)
            } else if old == .choosing {
                play()
            }
        }
        // Back from the background: jump straight to the end.
        .onChange(of: scenePhase) { _, new in
            guard new != .active, phase != .choosing else { return }
            task?.cancel()
            set(.done)
        }
        .onDisappear { task?.cancel() }
    }

    private var content: some View {
        VStack(spacing: MASpacing.md) {
            tiles
            if stage >= .shown, let outcome = phase.outcome(correct: question.correctIndex, timedOutMessage: timedOutMessage) {
                AnswerFeedbackCard(outcome: outcome, question: question, footer: footer)
                    .transition(reduceMotion ? .opacity
                                : .asymmetric(insertion: .opacity.combined(with: .offset(y: RevealTiming.cardRise)),
                                              removal: .opacity))
            }
        }
    }

    private var tiles: some View {
        AnswerTilesLayout(columns: usesTiles ? 2 : 1, kept: stage >= .moved ? kept : [],
                          spacing: usesTiles ? MASpacing.sm : MASpacing.xs) {
            ForEach(question.options.indices, id: \.self) { choice in
                tile(choice)
            }
        }
        // A late answer refused by the server moves the tiles again.
        .animation(reduceMotion ? nil : RevealTiming.move, value: kept)
    }

    private func tile(_ choice: Int) -> some View {
        let isGone = stage >= .revealed && !kept.contains(choice)
        let order = Double((0..<choice).filter { !kept.contains($0) }.count)
        let state = phase.state(of: choice, selected: selected, correct: question.correctIndex)
        return AnswerOptionButton(letter: LiveQuestion.letters[choice], text: question.options[choice],
                                  state: state, isTile: usesTiles) { if Date.now.timeIntervalSince(shownAt) >= 0.3 { onTap(choice) } }
            .background {
                // The sparks start on the right answer the moment it turns green.
                if stage >= .revealed, !reduceMotion, case .locked(let picked, _) = phase,
                   picked == choice, choice == question.correctIndex {
                    SparkBurst()
                }
            }
            .modifier(ComesIn(order: choice))
            .opacity(isGone ? 0 : 1)
            .scaleEffect(isGone && !reduceMotion ? RevealTiming.fadeScale : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: RevealTiming.fadeDuration)
                .delay(RevealTiming.fadeStart + order * RevealTiming.fadeStagger), value: isGone)
            .allowsHitTesting(!isGone)
            .accessibilityHidden(isGone)
    }

    // One task runs the steps, so leaving or a new question cancels all of it at once.
    private func play() {
        task?.cancel()
        guard !reduceMotion else {
            withAnimation(RevealTiming.reducedFade) { set(.done) }
            return
        }
        set(.revealed)
        let steps: [(RevealStage, Double, Animation)] = [
            (.moved, RevealTiming.moveStart, RevealTiming.move),
            (.shown, RevealTiming.cardStart, RevealTiming.card),
            (.done, RevealTiming.nextStart, RevealTiming.next),
        ]
        task = Task {
            let start = ContinuousClock.now
            for (stage, time, animation) in steps {
                try? await Task.sleep(until: start + .seconds(time), clock: .continuous)
                guard !Task.isCancelled else { return }
                withAnimation(animation) { set(stage) }
            }
        }
    }

    // Only the board of the current question writes the stage.
    private func set(_ stage: RevealStage, force: Bool = false) {
        guard force || reveal.questionID == question.id else { return }
        reveal = RevealState(questionID: question.id, stage: stage)
    }
}

// The answers in a grid (or one column for long answers). Once the question is over,
// the kept answers move to the top: two side by side, or one at full width.
// Every answer keeps its place in the list, so each tile is the same view as it moves.
struct AnswerTilesLayout: Layout {
    var columns: Int
    // Empty while choosing.
    var kept: [Int]
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let frames = frames(width: width, subviews: subviews)
        let shown = kept.isEmpty ? frames : kept.filter { frames.indices.contains($0) }.map { frames[$0] }
        return CGSize(width: width, height: shown.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, frame) in frames(width: bounds.width, subviews: subviews).enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                                  proposal: ProposedViewSize(frame.size))
        }
    }

    private func height(of subview: LayoutSubview, width: CGFloat) -> CGFloat {
        subview.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
    }

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        let columnWidth = columns > 1 ? (width - spacing) / 2 : width
        // The grid while choosing. Answers that fade away stay here.
        var frames: [CGRect] = []
        var y: CGFloat = 0
        var index = 0
        while index < subviews.count {
            let row = index..<min(index + max(columns, 1), subviews.count)
            let rowHeight = row.map { height(of: subviews[$0], width: columnWidth) }.max() ?? 0
            for (column, item) in row.enumerated() {
                frames.append(CGRect(x: CGFloat(column) * (columnWidth + spacing), y: y, width: columnWidth, height: rowHeight))
                _ = item
            }
            y += rowHeight + spacing
            index = row.upperBound
        }
        let shown = kept.filter { subviews.indices.contains($0) }
        guard !shown.isEmpty else { return frames }
        if shown.count == 2 && columns > 1 {
            // The player's answer on the left, the right answer next to it, same size as before.
            let rowHeight = shown.map { height(of: subviews[$0], width: columnWidth) }.max() ?? 0
            for (column, item) in shown.enumerated() {
                frames[item] = CGRect(x: CGFloat(column) * (columnWidth + spacing), y: 0, width: columnWidth, height: rowHeight)
            }
        } else {
            // One answer at full width, or long answers one under the other.
            var top: CGFloat = 0
            for item in shown {
                let itemHeight = height(of: subviews[item], width: width)
                frames[item] = CGRect(x: 0, y: top, width: width, height: itemHeight)
                top += itemHeight + spacing
            }
        }
        return frames
    }
}

// The bottom of a question screen: the hint while choosing, then Next (or a note).
// Both are always laid out, so the height never changes and nothing jumps.
struct QuestionBottomBar<Choosing: View, Revealed: View>: View {
    let isRevealed: Bool
    @ViewBuilder var choosing: () -> Choosing
    @ViewBuilder var revealed: () -> Revealed

    var body: some View {
        ZStack {
            choosing()
                .opacity(isRevealed ? 0 : 1)
                .accessibilityHidden(isRevealed)
            revealed()
                .opacity(isRevealed ? 1 : 0)
                .allowsHitTesting(isRevealed)
                .accessibilityHidden(!isRevealed)
        }
        .padding(.horizontal, MASpacing.page)
        .padding(.top, MASpacing.sm)
        .padding(.bottom, MASpacing.xs)
        .frame(maxWidth: MASpacing.readableWidth)
        .frame(maxWidth: .infinity)
        .background(Color.ma.bgBase.opacity(0.94))
    }
}
