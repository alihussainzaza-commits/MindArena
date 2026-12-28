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
            ScreenHeader(contextLabel: "\(result.kind.title) · \(result.difficulty.title)",
                         title: result.isPerfect ? "Perfect run!" : "Challenge complete",
                         subtitle: detail)

            LevelUpCard()

            HStack(spacing: MASpacing.md) {
                MetricTile(value: "+\(result.xp)", label: "Practice XP", icon: "bolt")
                MetricTile(value: "\(result.correct)/\(result.total)", label: "Correct", icon: "checkmark.circle")
            }

            if result.isPerfect {
                Label("No mistakes. That's the full \(XPEngine.miniGamePerfect) XP.", systemImage: "star.fill")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textCorrect)
            }

            InfoNote(text: "Practice XP saved · Multiplayer rank unchanged")

            PrimaryButton("Play again", icon: "arrow.clockwise", action: onPlayAgain)
            SecondaryButton("Done", action: onDone)
        }
        .onAppear { SoundPlayer.shared.play(.finished) }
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
