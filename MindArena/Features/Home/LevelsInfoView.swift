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

                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Text("What each level gives you")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                    Text("A title, a badge and something new to use. No level gives more points in a match.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    ForEach(LevelReward.allCases) { LevelRow(reward: $0, currentLevel: currentLevel) }
                }

                groupCard("How you earn XP") {
                    bullet("Multiplayer match", "\(XPEngine.perCorrectMultiplayer) XP per correct answer plus a placement bonus (\(placementText)).")
                    bullet("Bot practice", "\(XPEngine.perCorrectPractice) XP per correct answer plus \(XPEngine.practiceBase). Practice XP is kept separate from rankings.")
                    bullet("Mini-games", "\(XPEngine.miniGameComplete) XP for finishing, or \(XPEngine.miniGamePerfect) for a perfect run.")
                    bullet("Tournament champion", "A \(XPEngine.championBonus) XP bonus and the Campus Champion badge.")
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

// One level: its badge, title, xp and what it unlocks.
struct LevelRow: View {
    let reward: LevelReward
    let currentLevel: Int

    private var isUnlocked: Bool { reward.isUnlocked(atLevel: currentLevel) }
    private var isCurrent: Bool { reward.level == currentLevel }

    var body: some View {
        HStack(alignment: .top, spacing: MASpacing.md) {
            LevelBadge(reward: reward, size: 52, isUnlocked: isUnlocked)
            VStack(alignment: .leading, spacing: 2) {
                Text("Level \(reward.level) · \(reward.xpNeeded.formatted()) XP\(isCurrent ? " · You're here" : "")")
                    .font(MAFont.contextLabel)
                    .foregroundStyle(isCurrent ? Color.ma.textLink : Color.ma.textMuted)
                Text(reward.title)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Label(reward.unlockTitle, systemImage: isUnlocked ? "lock.open.fill" : "lock.fill")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(isUnlocked ? Color.ma.textCorrect : Color.ma.textMuted)
                    .padding(.top, 2)
                Text(reward.unlockDetail)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            Spacer(minLength: 0)
        }
        .padding(MASpacing.md)
        .background(isCurrent ? Color.ma.bgSelected : Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(isCurrent ? Color.ma.primary : Color.ma.borderInk, lineWidth: isCurrent ? 2 : 1)
        )
        .accessibilityElement(children: .combine)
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
