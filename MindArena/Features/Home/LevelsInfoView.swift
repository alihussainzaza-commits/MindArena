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
                ScreenHeader(title: "Levels & XP")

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
                    Text("Levels")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                    Text("Levels never give extra points.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    ForEach(LevelReward.allCases) { LevelRow(reward: $0, currentLevel: currentLevel) }
                }

                groupCard("How you earn XP") {
                    bullet("Multiplayer", "\(XPEngine.perCorrectMultiplayer) XP per right answer, plus your place: \(placementText).")
                    bullet("Private rooms", "\(XPEngine.privateRoomPercent)% of the multiplayer XP.")
                    bullet("Same players", "After \(XPEngine.maxGamesTogether) room games with the same player in 24 hours, games with them give no XP.")
                    bullet("Playing a quiz again", "\(replayText) of the XP. Tournaments and random mixes always give the full XP.")
                    bullet("Practice and Atlas", "\(XPEngine.perCorrectPractice) XP per right answer, plus \(XPEngine.practiceBase). Doesn't change your rank.")
                    bullet("Mini-games", "\(XPEngine.miniGameComplete) XP, or \(XPEngine.miniGamePerfect) if perfect.")
                    bullet("Tournament champion", "\(XPEngine.championBonus) XP and a badge.")
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.top, MASpacing.xs)
            .padding(.bottom, MASpacing.xl)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .screenTitle("Levels & XP")
    }

    // e.g. "1st 80 · 2nd 60 · 3rd 40 · 4th+ 20 · Draw 70"
    private var placementText: String {
        let places = ["1st", "2nd", "3rd"]
        let top = zip(places, XPEngine.placementBonuses).map { "\($0) \($1)" }
        return (top + ["4th+ \(XPEngine.otherPlacementBonus)", "Draw \(XPEngine.drawBonus)"]).joined(separator: " · ")
    }

    // e.g. "2nd time 50% · 3rd time 25% · 4th time and later 10%"
    private var replayText: String {
        let percents = XPEngine.replayPercents
        return percents.indices.dropFirst().map { index in
            let time = FirestoreProgressService.ordinal(index + 1)
            return "\(time) time\(index == percents.count - 1 ? " and later" : "") \(percents[index])%"
        }.joined(separator: " · ")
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
        .cardSurface(selected: isCurrent, fill: Color.ma.bgSurface, radius: MARadius.md)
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
