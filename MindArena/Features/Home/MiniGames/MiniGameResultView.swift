//
//  MiniGameResultView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 15/12/2026.
//

import SwiftUI

// Shown at the end of every mini-game: xp, score and a play again button.
struct MiniGameResultView: View {
    let result: MiniGameResult
    // Extra line from the game, e.g. "2 mismatches".
    var detail: String
    var onPlayAgain: () -> Void
    var onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.lg) {
            ScreenHeader(title: result.isPerfect ? "Perfect!" : "Well done!", subtitle: detail) {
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
                MetricTile(count: result.xp, sign: "+", label: "XP", icon: "bolt")
                MetricTile(value: "\(result.correct)/\(result.total)", label: "Correct", icon: "checkmark.circle")
            }

            if result.isPerfect {
                Label("No mistakes!", systemImage: "star.fill")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textCorrect)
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

#Preview("Perfect") {
    MiniGameResultView(result: MiniGameResult(kind: .memory, difficulty: .easy, correct: 3, total: 3, isPerfect: true),
                       detail: "All 3 pairs in 3 moves.", onPlayAgain: {}, onDone: {})
        .padding(MASpacing.page)
        .maScreenBackground()
}

#Preview("Not perfect · light") {
    MiniGameResultView(result: MiniGameResult(kind: .language, difficulty: .medium, correct: 3, total: 4, isPerfect: false),
                       detail: "3 of 4 sentences right first time.", onPlayAgain: {}, onDone: {})
        .padding(MASpacing.page)
        .maScreenBackground()
        .preferredColorScheme(.light)
}
