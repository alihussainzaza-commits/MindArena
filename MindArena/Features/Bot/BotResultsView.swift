//
//  BotResultsView.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import SwiftUI

struct BotResultsView: View {
    let result: BotMatchResult
    let saveState: BotMatchViewModel.SaveState
    let onRetrySave: () -> Void
    @Binding var path: [BotFlowRoute]
    let onPlayAgain: () -> Void

    var body: some View {
        RoomScreen(navigationTitle: "Results") {
            ScreenHeader(contextLabel: "Player · Practice complete",
                         title: result.playerWon ? "You beat Atlas." : "Atlas wins this one.",
                         subtitle: "Practice makes progress")

            LevelUpCard()

            AdaptiveStack {
                MetricTile(value: result.playerScore.formatted(), label: "Your points", icon: "person")
                MetricTile(value: result.atlasScore.formatted(), label: "Atlas points", icon: "cpu")
            }
            AdaptiveStack {
                MetricTile(value: "\(result.correct)/\(result.total)", label: "Correct · \(result.accuracy)%", icon: "checkmark")
                MetricTile(value: "+\(result.xpEarned)", label: "Practice XP", icon: "bolt")
            }

            CardView(fill: Color.ma.bgSelected) {
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Label(saveTitle, systemImage: saveIcon)
                        .font(MAFont.rowTitle)
                        .foregroundStyle(saveState == .failed ? Color.ma.textError : Color.ma.textCorrect)
                    Text(saveState == .failed ? "Check your connection, then try again." : "Multiplayer rank unchanged.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            .accessibilityElement(children: .combine)

            if saveState == .failed {
                SecondaryButton("Save again", icon: "arrow.clockwise", action: onRetrySave)
            }

            InfoNote(text: result.insight.isEmpty
                     ? "Adaptive insight: you finished on \(result.finalDifficulty.title). Fast, accurate answers raise the next difficulty. Two missed answers lower it. Practice at your own pace."
                     : "Adaptive insight: \(result.insight)",
                     icon: "lightbulb")

            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Another bot challenge", icon: "arrow.clockwise", action: onPlayAgain)
                SecondaryButton("Review answers", icon: "list.bullet.clipboard") { path.append(.review) }
                SecondaryButton("View practice history", icon: "clock.arrow.circlepath") { path.append(.history) }
            }
        }
        .navigationBarBackButtonHidden()
    }

    private var saveTitle: String {
        switch saveState {
        case .saving: "Saving practice XP…"
        case .saved: "Practice XP saved"
        case .failed: "Practice XP not saved"
        }
    }

    private var saveIcon: String {
        switch saveState {
        case .saving: "arrow.triangle.2.circlepath"
        case .saved: "checkmark.circle.fill"
        case .failed: "exclamationmark.triangle.fill"
        }
    }
}

// MARK: - Practice history

struct BotHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model = ProgressViewModel()

    private var practice: [HistoryEntry] { model.history.filter { $0.mode == .bot } }

    var body: some View {
        RoomScreen(navigationTitle: "Practice history") {
            ScreenHeader(contextLabel: "Player · Solo practice only", title: "Your practice journey")

            if model.state != .ready {
                ProgressStatusView(state: model.state) { Task { await model.load() } }
            } else if practice.isEmpty {
                EmptyStateView(icon: "cpu", title: "No bot matches yet",
                               message: "Play Atlas to start your practice history.")
            } else {
                VStack(spacing: MASpacing.sm) {
                    ForEach(practice) { HistoryRow(entry: $0) }
                }
            }

            InfoNote(text: "Practice XP and accuracy badges are separate from multiplayer rankings.", icon: "info.circle")

            SecondaryButton("Start a new bot match", icon: "play.fill") { dismiss() }
        }
        .task { await model.load() }
    }
}

#Preview("Bot results · light") {
    NavigationStack {
        BotResultsView(result: BotMatchResult(playerScore: 1240, atlasScore: 980, correct: 8, total: 10,
                                              xpEarned: 60, finalDifficulty: .hard),
                       saveState: .saved, onRetrySave: {}, path: .constant([])) {}
    }
    .preferredColorScheme(.light)
}

#Preview("Practice history · dark") {
    NavigationStack { BotHistoryView() }
        .preferredColorScheme(.dark)
}
