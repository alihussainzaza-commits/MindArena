//
//  LanguageGameView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 15/12/2026.
//

import SwiftUI

// Tap the words in the right order to rebuild the sentence.
struct LanguageGameView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var model: LanguageGameViewModel

    init(difficulty: Difficulty, service: MiniGameServiceProtocol? = nil) {
        _model = State(initialValue: LanguageGameViewModel(difficulty: difficulty, service: service))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                if let result = model.result {
                    MiniGameResultView(result: result,
                                       detail: "\(result.correct) of \(result.total) right first time",
                                       onPlayAgain: { model.restart() },
                                       onDone: { dismiss() })
                } else {
                    game
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.top, MASpacing.xs)
            .padding(.bottom, MASpacing.xl)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .screenTitle("Language")
        // The back button asks first while a game is running.
        .asksBeforeGoingBack(isActive: model.result == nil, title: "Leave the game?",
                             message: "This game won't be saved.")
        .onChange(of: model.result) { _, result in
            if let result { session.addXP(result.xp) }
        }
    }

    private var game: some View {
        VStack(alignment: .leading, spacing: MASpacing.lg) {
            ScreenHeader(contextLabel: "\(model.index + 1) of \(model.rounds.count)", title: "Put the words in order",
                         subtitle: "Tap a word to move it.")

            ProgressBarView(value: Double(model.index) / Double(max(1, model.rounds.count)))

            // The sentence being built.
            CardView(fill: Color.ma.bgSurface) {
                WordFlow(words: model.round.answer, style: .placed) { model.unpick($0) }
                    .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
                    .overlay(alignment: .topLeading) {
                        if model.round.answer.isEmpty {
                            Text("Your sentence")
                                .font(MAFont.caption)
                                .foregroundStyle(Color.ma.textMuted)
                        }
                    }
            }

            WordFlow(words: model.round.pool, style: .pool) { model.pick($0) }

            feedbackLabel

            if model.feedback == .correct {
                PrimaryButton(model.isLastRound ? "Results" : "Next", icon: "chevron.right") {
                    Task { await model.next() }
                }
            } else {
                PrimaryButton("Check", icon: "checkmark", isEnabled: model.round.isComplete) {
                    model.check()
                }
                SecondaryButton("Hint", icon: "lightbulb") { model.hint() }
            }
        }
    }

    // Colour plus an icon and text, so it isn't only colour.
    @ViewBuilder
    private var feedbackLabel: some View {
        switch model.feedback {
        case .correct:
            Label("Correct! Well done.", systemImage: "checkmark.circle.fill")
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textCorrect)
        case .wrong:
            Label("Not quite. Tap words to move them, or use a hint.", systemImage: "xmark.circle.fill")
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textError)
        case .none:
            EmptyView()
        }
    }
}

// Word chips that wrap onto new lines.
struct WordFlow: View {
    enum Style { case pool, placed }

    let words: [WordOrderRound.Word]
    let style: Style
    let onTap: (WordOrderRound.Word) -> Void

    var body: some View {
        FlowLayout(spacing: MASpacing.sm) {
            ForEach(words) { word in
                Button { onTap(word) } label: {
                    Text(word.text)
                        .font(MAFont.body.weight(.bold))
                        .foregroundStyle(style == .placed ? Color.ma.textOnPrimary : Color.ma.textPrimary)
                        .padding(.horizontal, MASpacing.lg)
                        .frame(minHeight: MASize.hitTarget)
                        .cardSurface(style == .placed ? Color.ma.language : Color.ma.bgSurface, radius: MARadius.tile)
                }
                    .buttonStyle(.pressable)
                    .accessibilityHint(style == .placed ? "Removes the word" : "Adds the word")
            }
        }
    }
}

// Simple wrapping layout: puts views in a row and moves to the next line when full.
struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.items {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var items: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let extra = row.items.isEmpty ? size.width : row.width + spacing + size.width
            if extra > width && !row.items.isEmpty {
                rows.append(row)
                row = Row()
            }
            row.width = row.items.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.items.append(index)
        }
        if !row.items.isEmpty { rows.append(row) }
        return rows
    }
}

#Preview("Medium") {
    NavigationStack {
        LanguageGameView(difficulty: .medium, service: MockMiniGameService())
    }
    .environment(SessionStore())
    .preferredColorScheme(.dark)
}

#Preview("Easy · light") {
    NavigationStack {
        LanguageGameView(difficulty: .easy, service: MockMiniGameService())
    }
    .environment(SessionStore())
    .preferredColorScheme(.light)
}
