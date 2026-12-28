//
//  LevelParts.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// The badge of one level. The colour changes every three levels, and a locked
// badge also has a lock, so it doesn't rely on colour.
struct LevelBadge: View {
    let reward: LevelReward
    var size: CGFloat = 48
    var isUnlocked = true

    private var color: Color {
        switch reward.level {
        case ...3: Color.ma.language
        case 4...6: Color.ma.reasoning
        case 7...9: Color.ma.memory
        default: Color.ma.general
        }
    }

    var body: some View {
        Image(systemName: "seal.fill")
            .resizable()
            .scaledToFit()
            .foregroundStyle(isUnlocked ? color : Color.ma.bgDisabled)
            .overlay {
                Image(systemName: isUnlocked ? reward.icon : "lock.fill")
                    .font(.system(size: size * 0.36, weight: .bold))
                    .foregroundStyle(isUnlocked ? Color.ma.textOnPrimary : Color.ma.textMuted)
            }
            .frame(width: size, height: size)
            .accessibilityElement()
            .accessibilityLabel("Level \(reward.level) badge, \(reward.title), \(isUnlocked ? "earned" : "locked")")
    }
}

// Shown once after reaching a level, on the results and on the home screens.
struct LevelUpCard: View {
    @Environment(SessionStore.self) private var session: SessionStore?

    var body: some View {
        if let session, let reward = session.newLevel {
            CardView {
                VStack(alignment: .leading, spacing: MASpacing.md) {
                    HStack(spacing: MASpacing.md) {
                        LevelBadge(reward: reward, size: 60)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Level \(reward.level)!")
                                .font(MAFont.contextLabel)
                                .textCase(.uppercase)
                                .foregroundStyle(Color.ma.textMuted)
                            Text(reward.title)
                                .font(MAFont.section)
                                .foregroundStyle(Color.ma.textPrimary)
                        }
                        Spacer(minLength: 0)
                        AtlasActor(act: .celebrate, actID: reward.level, size: 84, showsBubble: false)
                    }
                    Label("Unlocked: \(reward.unlockTitle)", systemImage: "lock.open.fill")
                        .font(MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textCorrect)
                    Text(reward.unlockDetail)
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    SecondaryButton("Nice!", icon: "hand.thumbsup") { session.closeNewLevel() }
                }
            }
        }
    }
}

// Takes the place of something the player hasn't unlocked yet. Tapping it shows the levels.
struct LockedRow: View {
    let reward: LevelReward

    var body: some View {
        NavigationLink {
            LevelsInfoView()
        } label: {
            ListRow(title: reward.unlockTitle, detail: nil,
                    icon: "lock.fill", tint: Color.ma.bgDisabled, trailing: "Level \(reward.level)")
        }
        .buttonStyle(.pressable)
        .accessibilityHint("Locked. Shows all the levels")
    }
}

#Preview("Level badges · dark") {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))]) {
        ForEach(LevelReward.allCases) { LevelBadge(reward: $0, size: 64, isUnlocked: $0.level < 11) }
    }
    .padding()
    .maScreenBackground()
    .preferredColorScheme(.dark)
}

#Preview("Level up · light") {
    LevelUpCard()
        .padding()
        .maScreenBackground()
        .environment({
            let store = SessionStore()
            store.debugSignIn(as: SeedData.player)
            store.addXP(600)
            return store
        }())
        .preferredColorScheme(.light)
}
