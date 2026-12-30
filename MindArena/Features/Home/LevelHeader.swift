//
//  LevelHeader.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// The coloured top of the Play page: who you are, your level and xp, and Atlas.
struct LevelHeader: View {
    let user: AppUser
    @Environment(\.dynamicTypeSize) private var typeSize

    // The xp the header shows. After a game it moves to the new number when the page is back.
    @State private var shownXP: Int?

    private var isTopLevel: Bool { user.level >= LevelReward.allCases.count }

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(user.displayName)
                        .font(MAFont.body)
                    Text("Level \(user.level)")
                        .font(MAFont.pageTitle)
                    Text(LevelSystem.title(forLevel: user.level))
                        .font(MAFont.pageTitle)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if !typeSize.isAccessibilitySize { atlas(size: 124) }
            }
            // Very large text needs the whole width, so Atlas is smaller and in the corner.
            .overlay(alignment: .topTrailing) {
                if typeSize.isAccessibilitySize { atlas(size: 88) }
            }

            XPBar(value: LevelSystem.progressInLevel(fromTotalXP: shownXP ?? user.totalXP))

            AdaptiveStack {
                HStack(spacing: 4) {
                    CountingText(value: Double(shownXP ?? user.totalXP))
                    Text("XP")
                }
                .accessibilityElement(children: .combine)
                Spacer()
                if !isTopLevel {
                    Text("\(LevelSystem.xpToNextLevel(fromTotalXP: user.totalXP).formatted()) XP to Level \(user.level + 1)")
                }
            }
            .font(MAFont.caption.weight(.semibold))

            if !isTopLevel {
                Label("Next: \(LevelSystem.reward(forLevel: user.level + 1).unlockTitle)", systemImage: "lock.fill")
                    .font(MAFont.caption)
            }

            AdaptiveStack {
                HStack(spacing: MASpacing.sm) {
                    LevelBadge(reward: LevelSystem.reward(forLevel: user.level), size: 36)
                    Text(user.weeklyRank > 0 ? "Weekly rank #\(user.weeklyRank)" : "Not ranked yet")
                        .font(MAFont.rowTitle)
                }
                Spacer()
                NavigationLink(value: HomeRoute.levelsInfo) {
                    Text("Levels & XP")
                        .font(MAFont.rowTitle)
                        .padding(.horizontal, MASpacing.lg)
                        .frame(minHeight: MASize.hitTarget)
                        .background(Color.ma.textOnHeader.opacity(0.14), in: Capsule())
                }
                .buttonStyle(.pressable)
            }
        }
        .foregroundStyle(Color.ma.textOnHeader)
        .levelHeaderBlock()
        .onAppear { showXP() }
        .onChange(of: user.totalXP) { showXP() }
    }

    private func atlas(size: CGFloat) -> some View {
        AtlasStage(name: user.displayName.split(separator: " ").first.map(String.init) ?? "", size: size)
            .environment(\.isOnDarkHeader, true)
            .headerCharacter()
    }

    private func showXP() {
        guard shownXP != nil else {
            shownXP = user.totalXP
            return
        }
        withAnimation(.easeOut(duration: 0.9).delay(0.4)) { shownXP = user.totalXP }
    }
}

// Lime bar on the dark header.
private struct XPBar: View {
    let value: Double

    var body: some View {
        GeometryReader { geo in
            Capsule().fill(Color.ma.textOnPrimary.opacity(0.5))
                .overlay(alignment: .leading) {
                    Capsule().fill(Color.ma.accent)
                        .frame(width: max(14, geo.size.width * min(max(value, 0), 1)))
                }
        }
        .frame(height: 14)
        .accessibilityElement()
        .accessibilityLabel("Level progress")
        .accessibilityValue("\(Int(value * 100)) percent")
    }
}
