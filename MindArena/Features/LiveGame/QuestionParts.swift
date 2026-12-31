//
//  QuestionParts.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// The parts every question screen uses: practice, live rooms, tournaments and Atlas.

// A ring that gets shorter every second. It pulses in the last 5 seconds.
struct RingTimer: View {
    let secondsLeft: Int
    let total: Int
    var size: CGFloat = 104
    // While the time stands still, e.g. paused or already answered.
    var isStopped = false

    @ReducedMotion private var reduceMotion
    @State private var isPulsing = false

    private var part: Double { total > 0 ? Double(secondsLeft) / Double(total) : 0 }
    private var isLastSeconds: Bool { secondsLeft <= 5 && secondsLeft > 0 && !isStopped }

    var body: some View {
        ZStack {
            Circle().stroke(Color.ma.bgHighlight, lineWidth: size * 0.12)
            Circle()
                .trim(from: 0, to: part)
                .stroke(isLastSeconds ? Color.ma.wrong : Color.ma.primary, style: StrokeStyle(lineWidth: size * 0.12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .motion(.linear(duration: 0.9), value: secondsLeft)
            VStack(spacing: 0) {
                Text("\(secondsLeft)s")
                    .font(.system(size: size * 0.27, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                Text(isStopped ? "Stopped" : "left")
                    .font(.system(size: size * 0.12, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(Color.ma.textPrimary)
        }
        .frame(width: size, height: size)
        .padding(size * 0.06)
        // Keeps the ring easy to see on the soft circle of the header.
        .background(Color.ma.bgSurface, in: Circle())
        .scaleEffect(isPulsing ? 1.06 : 1)
        .onChange(of: secondsLeft) {
            guard isLastSeconds, !reduceMotion else { return }
            withAnimation(.easeOut(duration: 0.15)) { isPulsing = true }
            withAnimation(.easeIn(duration: 0.35).delay(0.15)) { isPulsing = false }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Time left")
        .accessibilityValue("\(secondsLeft) seconds\(isStopped ? ", stopped" : "")")
    }
}

// One piece for every question. The ones that are done and the current one are filled.
struct SegmentedProgress: View {
    let current: Int
    let count: Int

    var body: some View {
        HStack(spacing: count > 12 ? 3 : 6) {
            ForEach(0..<max(count, 1), id: \.self) { index in
                Capsule().fill(index <= current ? Color.ma.primary : Color.ma.bgHighlight)
                    .frame(height: 9)
            }
        }
        .motion(.spring(duration: 0.3), value: current)
        .accessibilityElement()
        .accessibilityLabel("Question \(current + 1) of \(count)")
    }
}

// The top of a question screen: which question, the score and the time.
struct QuestionHeader<Extra: View>: View {
    var label: String?
    let index: Int
    let count: Int
    let score: Int
    // nil when the quiz has no timer.
    let secondsLeft: Int?
    let totalSeconds: Int
    var isStopped = false
    @ViewBuilder var extra: () -> Extra
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.lg) {
            AnyLayout(typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(alignment: .center))) {
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    if let label {
                        Text(label)
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                    }
                    Text("Question\n\(index + 1) of \(count)")
                        .font(MAFont.pageTitle)
                        .foregroundStyle(Color.ma.textPrimary)
                        .accessibilityLabel("Question \(index + 1) of \(count)")
                        .accessibilityAddTraits(.isHeader)
                    Text("\(Text(score.formatted()).bold()) points")
                        .font(MAFont.body)
                        .monospacedDigit()
                        .foregroundStyle(Color.ma.textPrimary)
                        .contentTransition(.numericText())
                        .motion(.spring(duration: 0.4), value: score)
                    extra()
                }
                Spacer(minLength: MASpacing.sm)
                if let secondsLeft {
                    RingTimer(secondsLeft: secondsLeft, total: totalSeconds, isStopped: isStopped)
                } else {
                    Label("No timer", systemImage: "infinity")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            SegmentedProgress(current: index, count: count)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .headerBlock()
    }
}

extension QuestionHeader where Extra == EmptyView {
    init(label: String? = nil, index: Int, count: Int, score: Int, secondsLeft: Int?, totalSeconds: Int, isStopped: Bool = false) {
        self.init(label: label, index: index, count: count, score: score, secondsLeft: secondsLeft,
                  totalSeconds: totalSeconds, isStopped: isStopped) { EmptyView() }
    }
}

// The question in the middle of a card, with its category on top.
struct QuestionCard: View {
    let question: LiveQuestion
    var label: String?

    var body: some View {
        CardView(cornerRadius: MARadius.hero) {
            VStack(spacing: MASpacing.sm) {
                if let label {
                    Text(label)
                        .font(MAFont.caption.weight(.bold))
                        .foregroundStyle(question.category.textColor)
                }
                Text(question.text)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(Color.ma.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let media = question.media {
                    QuestionMediaView(media: media, showsDetails: false)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, MASpacing.sm)
        }
        .accessibilityElement(children: question.media == nil ? .combine : .contain)
    }
}

// The four answers in two columns. Long answers and large text get one column.
struct AnswerGrid: View {
    let question: LiveQuestion
    let state: (Int) -> AnswerOptionButton.OptionState
    let onSelect: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var usesTiles: Bool { Self.usesTiles(question, typeSize: typeSize) }

    // Also used by the answer board, so both pick the same layout.
    static func usesTiles(_ question: LiveQuestion, typeSize: DynamicTypeSize) -> Bool {
        typeSize < .xxLarge && question.options.allSatisfy { option in
            option.count <= 26 && !option.split(separator: " ").contains { $0.count > 14 }
        }
    }

    var body: some View {
        Group {
            if usesTiles {
                VStack(spacing: MASpacing.md) {
                    ForEach(Array(stride(from: 0, to: question.options.count, by: 2)), id: \.self) { first in
                        HStack(spacing: MASpacing.md) {
                            ForEach(first..<min(first + 2, question.options.count), id: \.self) { tile($0) }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                VStack(spacing: MASpacing.sm) {
                    ForEach(question.options.indices, id: \.self) { tile($0) }
                }
            }
        }
        // New tiles for a new question, so they come in again.
        .id(question.id)
    }

    private func tile(_ choice: Int) -> some View {
        AnswerOptionButton(letter: LiveQuestion.letters[choice], text: question.options[choice],
                           state: state(choice), isTile: usesTiles,
                           selectedHint: "Activate again to confirm your answer.") { onSelect(choice) }
            .modifier(ComesIn(order: choice))
    }
}

// Shown where the Submit button was: a second tap on the picked answer sends it.
struct AnswerHint: View {
    let hasPick: Bool

    var body: some View {
        Text(hasPick ? "Tap again to confirm" : "Pick an answer")
            .font(MAFont.caption.weight(.semibold))
            .foregroundStyle(hasPick ? Color.ma.textAccent : Color.ma.textMuted)
            .contentTransition(.opacity)
            .motion(.easeOut(duration: 0.2), value: hasPick)
            .frame(maxWidth: .infinity)
    }
}

// The tiles come in one after another. They can be tapped from the start.
struct ComesIn: ViewModifier {
    let order: Int
    @ReducedMotion private var reduceMotion
    @State private var isIn = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isIn || reduceMotion ? 1 : 0.86)
            .opacity(isIn || reduceMotion ? 1 : 0.3)
            .onAppear {
                withAnimation(.spring(duration: 0.32, bounce: 0.35).delay(Double(order) * 0.05)) { isIn = true }
            }
    }
}

extension AnswerPhase {
    // How an answer looks in this phase.
    func state(of choice: Int, selected: Int?, correct: Int) -> AnswerOptionButton.OptionState {
        switch self {
        case .choosing: selected == choice ? .selected : .idle
        case .locked(let picked, _): choice == correct ? .correct : choice == picked ? .wrong : .locked
        case .timedOut: choice == correct ? .correct : .locked
        }
    }
}

#Preview("Question · light") {
    ScrollView {
        VStack(spacing: MASpacing.xl) {
            QuestionHeader(label: "Medium", index: 2, count: 10, score: 650, secondsLeft: 16, totalSeconds: 20)
            QuestionCard(question: SeedData.liveQuestions[0], label: "Reasoning · Hard")
            AnswerGrid(question: SeedData.liveQuestions[0], state: { $0 == 1 ? .selected : $0 == 2 ? .correct : $0 == 3 ? .wrong : .idle }) { _ in }
        }
        .padding(.horizontal, MASpacing.page)
    }
    .maScreenBackground()
    .preferredColorScheme(.light)
}
