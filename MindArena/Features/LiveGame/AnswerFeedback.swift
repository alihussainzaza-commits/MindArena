//
//  AnswerFeedback.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 22/12/2026.
//

import SwiftUI

// True if motion is turned down in iOS settings or in the app's own preferences.
@propertyWrapper
struct ReducedMotion: DynamicProperty {
    @Environment(\.accessibilityReduceMotion) private var system
    @AppStorage(AppPreferences.reducedMotion) private var app = false

    var wrappedValue: Bool { system || app }
}

// How a question ended, for the feedback card.
enum AnswerOutcome: Equatable {
    case correct(points: Int)
    case wrong
    case timedOut(message: String)
}

// The card shown after answering. Used in live matches and against Atlas.
// Extra lines (total score, what Atlas picked) go in the footer.
struct AnswerFeedbackCard<Footer: View>: View {
    let outcome: AnswerOutcome
    let question: LiveQuestion
    @ViewBuilder let footer: () -> Footer

    @ReducedMotion private var reduceMotion
    @State private var appeared = false
    // VoiceOver goes to the result first, then the explanation, then Next.
    @AccessibilityFocusState private var isFocused: Bool

    var body: some View {
        // The answer board moves the card in. Here the icon pops and the parts fade in after it.
        VStack(alignment: .leading, spacing: 0) {
            header
                .accessibilityElement(children: .combine)
                .accessibilityFocused($isFocused)
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                if !question.explanation.isEmpty {
                    explanation
                        .modifier(FadesIn(isIn: appeared, order: 1))
                }
                footer()
                    .modifier(FadesIn(isIn: appeared, order: 2))
            }
            .padding(.horizontal, MASpacing.md)
            .padding(.vertical, MASpacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .cardSurface(radius: MARadius.lg)
        .onAppear {
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(duration: 0.35, bounce: 0.45)) { appeared = true }
            }
            isFocused = true
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: Parts

    private var header: some View {
        HStack(spacing: MASpacing.md) {
            Image(systemName: icon)
                .font(.title3.weight(.bold))
                .foregroundStyle(Color.ma.textOnPrimary)
                .frame(width: 40, height: 40)
                .background(tint, in: Circle())
                .scaleEffect(appeared || reduceMotion ? 1 : 0.4)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: MASpacing.xs) {
                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.ma.textPrimary)
                if case .correct(let points) = outcome {
                    pointBadges(points)
                } else {
                    Text(subtitle)
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, MASpacing.md)
        .padding(.vertical, MASpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(headerTint)
    }

    private func pointBadges(_ points: Int) -> some View {
        // The badges go under each other if they don't fit, e.g. with large text.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: MASpacing.sm) { badges(points) }
            VStack(alignment: .leading, spacing: MASpacing.xs) { badges(points) }
        }
    }

    @ViewBuilder
    private func badges(_ points: Int) -> some View {
        badge("+\(points) points", icon: "star.fill")
        if points > question.difficulty.basePoints {
            badge("Speed bonus", icon: "bolt.fill")
        }
    }

    private func badge(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(MAFont.caption.weight(.bold))
            .lineLimit(1)
            .foregroundStyle(Color.ma.textOnPrimary)
            .padding(.horizontal, MASpacing.sm)
            .padding(.vertical, MASpacing.xs)
            .background(Color.ma.accent, in: Capsule())
    }

    private var explanation: some View {
        HStack(alignment: .top, spacing: MASpacing.md) {
            Image(systemName: "lightbulb.fill")
                .foregroundStyle(Color.ma.gold)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Why?")
                    .font(MAFont.caption.weight(.bold))
                    .foregroundStyle(Color.ma.textPrimary)
                Text(question.explanation)
                    .font(MAFont.body)
                    .foregroundStyle(Color.ma.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(MASpacing.sm)
        .background(Color.ma.bgHighlight, in: RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: Text and colour for each outcome

    private var isCorrect: Bool {
        if case .correct = outcome { return true }
        return false
    }

    private var title: String {
        switch outcome {
        case .correct: "Correct!"
        case .wrong: "Not quite"
        case .timedOut: "Time's up"
        }
    }

    private var subtitle: String {
        switch outcome {
        case .correct: ""
        case .wrong: "You'll get the next one."
        case .timedOut(let message): message
        }
    }

    private var icon: String {
        switch outcome {
        case .correct: "checkmark"
        case .wrong: "xmark"
        case .timedOut: "clock.fill"
        }
    }

    private var tint: Color {
        switch outcome {
        case .correct: Color.ma.correct
        case .wrong: Color.ma.wrong
        case .timedOut: Color.ma.general
        }
    }

    private var headerTint: Color {
        switch outcome {
        case .correct: Color.ma.correctTint
        case .wrong: Color.ma.wrongTint
        case .timedOut: Color.ma.warningTint
        }
    }
}

// The parts of the result card fade in one after the other.
private struct FadesIn: ViewModifier {
    let isIn: Bool
    let order: Int
    @ReducedMotion private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(isIn ? 1 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2).delay(Double(order) * RevealTiming.partStagger),
                       value: isIn)
    }
}

// A quick burst of dots in the category colours, for a right answer.
struct SparkBurst: View {
    @State private var burst = false

    private let colors = [Color.ma.accent, Color.ma.primary, Color.ma.reasoning,
                          Color.ma.creativity, Color.ma.language, Color.ma.general]

    var body: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { index in
                let angle = Double(index) / 12 * 2 * .pi
                let distance: CGFloat = burst ? (index.isMultiple(of: 2) ? 52 : 38) : 8
                Circle()
                    .fill(colors[index % colors.count])
                    .frame(width: 7, height: 7)
                    .offset(x: cos(angle) * distance, y: sin(angle) * distance)
                    .opacity(burst ? 0 : 1)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.8).delay(0.15)) { burst = true }
        }
        .accessibilityHidden(true)
    }
}

#Preview("Feedback · dark") {
    ScrollView {
        VStack(spacing: MASpacing.lg) {
            AnswerFeedbackCard(outcome: .correct(points: 650), question: SeedData.liveQuestions[0]) {}
            AnswerFeedbackCard(outcome: .wrong, question: SeedData.liveQuestions[0]) {}
            AnswerFeedbackCard(outcome: .timedOut(message: "No answer was sent, so this one scores 0."),
                               question: SeedData.liveQuestions[0]) {}
        }
        .padding()
    }
    .maScreenBackground()
    .preferredColorScheme(.dark)
}

#Preview("Feedback · light") {
    ScrollView {
        VStack(spacing: MASpacing.sm) {
            AnswerOptionButton(letter: "A", text: "Not picked", state: .idle) {}
            AnswerOptionButton(letter: "B", text: "Picked", state: .selected) {}
            AnswerOptionButton(letter: "C", text: "Right", state: .correct) {}
            AnswerOptionButton(letter: "D", text: "Wrong", state: .wrong) {}
            AnswerOptionButton(letter: "A", text: "Faded", state: .locked) {}
            AnswerFeedbackCard(outcome: .correct(points: 650), question: SeedData.liveQuestions[0]) {}
            AnswerFeedbackCard(outcome: .wrong, question: SeedData.liveQuestions[0]) {}
        }
        .padding()
    }
    .maScreenBackground()
    .preferredColorScheme(.light)
}
