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
    var newBadge: BadgeUnlock?
    let onRetrySave: () -> Void
    @Binding var path: [BotFlowRoute]
    let onPlayAgain: () -> Void
    let onDone: () -> Void

    var body: some View {
        RoomScreen(navigationTitle: "Results") {
            ScreenHeader(title: result.isDraw ? "It's a draw!" : result.playerWon ? "You won!" : "So close!") {
                AtlasReaction(outcome: result.isDraw ? .draw : result.playerWon ? .beatAtlas : .lostToAtlas)
                    .frame(maxWidth: .infinity)
            }

            LevelUpCard()

            if let newBadge { NewBadgeCard(unlock: newBadge, showsAtlas: false) }

            AdaptiveStack {
                MetricTile(count: result.playerScore, label: "You", icon: "person")
                MetricTile(count: result.atlasScore, label: "Atlas", icon: "cpu")
            }
            AdaptiveStack {
                MetricTile(value: "\(result.correct)/\(result.total)", label: "Correct · \(result.accuracy)%", icon: "checkmark")
                MetricTile(count: result.xpEarned, sign: "+", label: "XP", icon: "bolt")
            }

            CardView(fill: Color.ma.bgSelected) {
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Label(saveTitle, systemImage: saveIcon)
                        .font(MAFont.rowTitle)
                        .foregroundStyle(saveState == .failed ? Color.ma.textError : Color.ma.textCorrect)
                    Text(saveState == .failed ? "Check your connection." : "Rank unchanged.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            .accessibilityElement(children: .combine)

            if saveState == .failed {
                SecondaryButton("Save again", icon: "arrow.clockwise", action: onRetrySave)
            }

            InfoNote(text: result.insight.isEmpty
                     ? "You finished on \(result.finalDifficulty.title)."
                     : result.insight,
                     icon: "lightbulb")

            VStack(spacing: MASpacing.sm) {
                // Waits for the save, so the xp of this match isn't missed.
                PrimaryButton("Play again", icon: "arrow.clockwise", isEnabled: saveState != .saving, action: onPlayAgain)
                SecondaryButton("Review answers", icon: "list.bullet.clipboard") { path.append(.review) }
                SecondaryButton("Past games", icon: "clock.arrow.circlepath") { path.append(.history) }
                SecondaryButton("Done", icon: "checkmark", action: onDone)
            }
        }
        .navigationBarBackButtonHidden()
        // Also at the top, so nobody has to scroll to find the way out.
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Done", action: onDone) }
        }
        .overlay {
            ResultEffect(outcome: result.isDraw ? .draw : result.playerWon ? .won : .lost)
        }
    }

    private var saveTitle: String {
        switch saveState {
        case .saving: "Saving…"
        case .saved: "XP saved"
        case .failed: "XP not saved"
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
    // From the Progress tab. The other pages already have a play button one step back.
    var showsPlay = false
    @State private var model = ProgressViewModel()

    private var practice: [HistoryEntry] { model.history.filter { $0.mode == .bot } }

    var body: some View {
        RoomScreen(navigationTitle: "Practice history") {
            ScreenHeader(title: "Past games", character: .atlas)

            if model.state != .ready {
                ProgressStatusView(state: model.state) { Task { await model.load() } }
            } else if practice.isEmpty {
                EmptyStateView(icon: "cpu", title: "No games yet",
                               message: "Play Atlas first.")
            } else {
                VStack(spacing: MASpacing.sm) {
                    ForEach(practice) { HistoryRow(entry: $0) }
                }
            }

            InfoNote(text: "These games don't change your rank.", icon: "info.circle")

            if showsPlay {
                NavigationLink(value: BotRoute.setup) {
                    ButtonLabel(title: "Play Atlas", icon: "play.fill", style: .secondary)
                }
                .buttonStyle(.pressable)
            }
        }
        .task { await model.load() }
    }
}

#Preview("Bot results · light") {
    NavigationStack {
        BotResultsView(result: BotMatchResult(playerScore: 1240, atlasScore: 980, correct: 8, total: 10,
                                              xpEarned: 60, finalDifficulty: .hard),
                       saveState: .saved, newBadge: BadgeUnlock(badge: .quickThinker, tier: .gold), onRetrySave: {}, path: .constant([]), onPlayAgain: {}, onDone: {})
    }
    .preferredColorScheme(.light)
}

#Preview("Practice history · dark") {
    NavigationStack { BotHistoryView() }
        .preferredColorScheme(.dark)
}
