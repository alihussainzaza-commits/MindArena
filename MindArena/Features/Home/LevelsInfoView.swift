//
//  LevelsInfoView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// MARK: - Levels & XP

// Explains how XP works and shows the full level table.
struct LevelsInfoView: View {
    @Environment(SessionStore.self) private var session

    private var totalXP: Int { session.currentUser?.totalXP ?? 0 }
    private var currentLevel: Int { LevelSystem.level(for: totalXP) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(contextLabel: "Player",
                             title: "Levels & XP",
                             subtitle: "Earn XP as you play to rise through the levels.")

                CardView {
                    VStack(alignment: .leading, spacing: MASpacing.sm) {
                        Text("You're here")
                            .font(MAFont.contextLabel)
                            .foregroundStyle(Color.ma.textMuted)
                        Text(LevelSystem.summaryLine(forTotalXP: totalXP))
                            .font(MAFont.rowTitle)
                            .foregroundStyle(Color.ma.textPrimary)
                        ProgressBarView(value: LevelSystem.progressInLevel(fromTotalXP: totalXP))
                    }
                }

                groupCard("How you earn XP") {
                    bullet("Multiplayer match", "\(XPEngine.perCorrectMultiplayer) XP per correct answer plus a placement bonus (\(placementText)).")
                    bullet("Bot practice", "\(XPEngine.perCorrectPractice) XP per correct answer plus \(XPEngine.practiceBase). Practice XP is kept separate from rankings.")
                    bullet("Mini-games", "\(XPEngine.miniGameComplete) XP for finishing, or \(XPEngine.miniGamePerfect) for a perfect run.")
                    bullet("Tournament champion", "A \(XPEngine.championBonus) XP bonus and the Campus Champion badge.")
                }

                groupCard("Levels") {
                    ForEach(Array(LevelSystem.thresholds.enumerated()), id: \.offset) { index, threshold in
                        let level = index + 1
                        LevelRow(level: level,
                                 title: LevelSystem.title(forLevel: level),
                                 xp: threshold,
                                 isCurrent: level == currentLevel)
                    }
                }

                groupCard("What levels unlock") {
                    bullet("Looks only", "Levels unlock titles and profile colours, never an advantage in a match.")
                    bullet("From Level 3", "Host a private friend challenge.")
                    bullet("From Level 5", "Hard difficulty is recommended for you.")
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Levels & XP")
        .navigationBarTitleDisplayMode(.inline)
    }

    // e.g. "1st 80 · 2nd 60 · 3rd 40 · 4th+ 20"
    private var placementText: String {
        let places = ["1st", "2nd", "3rd"]
        let top = zip(places, XPEngine.placementBonuses).map { "\($0) \($1)" }
        return (top + ["4th+ \(XPEngine.otherPlacementBonus)"]).joined(separator: " · ")
    }

    // A titled card with a list of points inside.
    @ViewBuilder
    private func groupCard<Content: View>(_ title: String, @ViewBuilder content: @escaping () -> Content) -> some View {
        VStack(alignment: .leading, spacing: MASpacing.sm) {
            Text(title)
                .font(MAFont.section)
                .foregroundStyle(Color.ma.textPrimary)
            CardView {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    content()
                }
            }
        }
    }

    // One point with a title and a short explanation.
    private func bullet(_ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: MASpacing.sm) {
            Image(systemName: "bolt.fill")
                .font(.caption)
                .foregroundStyle(Color.ma.highlight)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Text(detail)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
        }
    }
}

// One line of the level table.
struct LevelRow: View {
    let level: Int
    let title: String
    let xp: Int
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: MASpacing.md) {
            Text("L\(level)")
                .font(MAFont.rowTitle)
                .monospacedDigit()
                .foregroundStyle(isCurrent ? Color.ma.textOnPrimary : Color.ma.textPrimary)
                .frame(width: 40, height: 32)
                .background(isCurrent ? Color.ma.primary : Color.ma.bgSelected)
                .clipShape(RoundedRectangle(cornerRadius: MARadius.sm, style: .continuous))
            Text(title)
                .font(MAFont.body)
                .foregroundStyle(Color.ma.textPrimary)
            Spacer()
            Text("\(xp.formatted()) XP")
                .font(MAFont.caption)
                .monospacedDigit()
                .foregroundStyle(Color.ma.textMuted)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Level \(level), \(title), \(xp) XP\(isCurrent ? ", current level" : "")")
    }
}

#Preview("Levels & XP") {
    NavigationStack {
        LevelsInfoView()
            .environment({
                let store = SessionStore()
                store.debugSignIn(as: SeedData.player)
                return store
            }())
    }
}
