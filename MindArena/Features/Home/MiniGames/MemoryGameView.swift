//
//  MemoryGameView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 15/12/2026.
//

import SwiftUI

// Flip two cards at a time and find all the matching pairs.
struct MemoryGameView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model: MemoryGameViewModel

    init(difficulty: Difficulty, service: MiniGameServiceProtocol? = nil) {
        _model = State(initialValue: MemoryGameViewModel(difficulty: difficulty, service: service))
    }

    private let columns = [GridItem(.adaptive(minimum: 72, maximum: 110), spacing: MASpacing.md)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                if let result = model.result {
                    MiniGameResultView(result: result, detail: model.resultDetail,
                                       onPlayAgain: { model.restart() },
                                       onDone: { dismiss() })
                } else {
                    game
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Memory")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: model.result) { _, result in
            if let result { session.addXP(result.xp) }
        }
    }

    private var game: some View {
        VStack(alignment: .leading, spacing: MASpacing.lg) {
            ScreenHeader(contextLabel: "Memory · \(model.difficulty.title)",
                         title: "Find the pairs",
                         subtitle: "Tap two cards. Matching pairs stay face up; different cards turn back over.")

            HStack {
                Label("\(model.board.moves) moves", systemImage: "hand.tap")
                Spacer()
                Label("\(model.board.mismatches) mismatches", systemImage: "xmark.circle")
            }
            .font(MAFont.caption)
            .foregroundStyle(Color.ma.textMuted)

            LazyVGrid(columns: columns, spacing: MASpacing.md) {
                ForEach(Array(model.board.cards.enumerated()), id: \.element.id) { index, card in
                    Button {
                        Task { await model.tap(index) }
                    } label: {
                        MemoryCardView(card: card)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(label(for: card, at: index))
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: model.board.cards)
        }
    }

    private func label(for card: MemoryBoard.Card, at index: Int) -> String {
        let name = card.symbol.replacingOccurrences(of: ".fill", with: "")
        if card.isMatched { return "Card \(index + 1), \(name), matched" }
        return card.isFaceUp ? "Card \(index + 1), \(name)" : "Card \(index + 1), face down"
    }
}

// One card: the back shows a question mark, the front shows the symbol.
struct MemoryCardView: View {
    let card: MemoryBoard.Card

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .fill(card.isFaceUp ? (card.isMatched ? Color.ma.memory : Color.ma.bgSelected) : Color.ma.bgSurface)
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(card.isMatched ? Color.ma.correct : Color.ma.borderInk, lineWidth: card.isMatched ? 2 : 1)
            Image(systemName: card.isFaceUp ? card.symbol : "questionmark")
                .font(.title2.weight(.semibold))
                .foregroundStyle(card.isMatched ? Color.ma.textOnPrimary
                                 : (card.isFaceUp ? Color.ma.textPrimary : Color.ma.textMuted))
        }
        .aspectRatio(0.8, contentMode: .fit)
    }
}

#Preview("Easy") {
    NavigationStack {
        MemoryGameView(difficulty: .easy, service: MockMiniGameService())
    }
    .environment(SessionStore())
}

#Preview("Hard · light") {
    NavigationStack {
        MemoryGameView(difficulty: .hard, service: MockMiniGameService())
    }
    .environment(SessionStore())
    .preferredColorScheme(.light)
}
