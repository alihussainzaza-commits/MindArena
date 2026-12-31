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
    @ReducedMotion private var reduceMotion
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
            .padding(.top, MASpacing.xs)
            .padding(.bottom, MASpacing.xl)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .screenTitle("Memory")
        // The back button asks first while a game is running.
        .asksBeforeGoingBack(isActive: model.result == nil, title: "Leave the game?",
                             message: "This game won't be saved.")
        .onChange(of: model.result) { _, result in
            if let result { session.addXP(result.xp) }
        }
    }

    private var game: some View {
        VStack(alignment: .leading, spacing: MASpacing.lg) {
            ScreenHeader(title: "Find the pairs",
                         subtitle: "Tap two cards.")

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
                    .buttonStyle(.pressable)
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
            Color.clear
            Image(systemName: card.isFaceUp ? card.symbol : "questionmark")
                .font(.title2.weight(.semibold))
                .foregroundStyle(card.isMatched ? Color.ma.textOnPrimary
                                 : (card.isFaceUp ? Color.ma.textPrimary : Color.ma.textMuted))
        }
        .cardSurface(card.isFaceUp ? (card.isMatched ? Color.ma.memory : Color.ma.primaryTint) : Color.ma.bgSurface,
                     radius: MARadius.tile)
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
