//
//  ProgressHomeView.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import SwiftUI

// Screens pushed from the Progress tab.
enum ProgressRoute: Hashable {
    case badges
    case history
    case game(HistoryEntry)
}

extension View {
    func progressDestinations() -> some View {
        navigationDestination(for: ProgressRoute.self) { route in
            switch route {
            case .badges: BadgesView()
            case .history: MatchHistoryView()
            case .game(let entry): PastGameDetailsView(entry: entry)
            }
        }
    }
}

// Loads badges and history for the progress screens.
@MainActor
@Observable
final class ProgressViewModel {
    private(set) var badges: [BadgeProgress] = []
    private(set) var history: [HistoryEntry] = []
    private(set) var week: WeekSummary?

    private let service: ProgressServiceProtocol

    init(service: ProgressServiceProtocol? = nil) {
        self.service = service ?? FirestoreProgressService()
    }

    var earnedCount: Int { badges.filter(\.isEarned).count }

    // This week's challenge, worked out from the saved history.
    var challenge: BadgeEvaluator.WeeklyChallenge {
        BadgeEvaluator.weeklyChallenge(weekID: Date.now.weekID, history: history)
    }

    // The unearned badge the player is closest to.
    var nextBadge: BadgeProgress? {
        badges.filter { !$0.isEarned }
            .max { Double($0.current) / Double($0.target) < Double($1.current) / Double($1.target) }
    }

    // Returns any champion xp picked up, so the level card can move straight away.
    @discardableResult
    func load() async -> Int {
        let championXP = await service.claimChampionRewards()
        badges = await service.badges()
        history = await service.history()
        week = await service.weekSummary()
        return championXP
    }
}

struct ProgressHomeView: View {
    @Environment(SessionStore.self) private var session
    @State private var model = ProgressViewModel()

    private var user: AppUser { session.currentUser ?? SeedData.player }

    var body: some View {
        RoomScreen(navigationTitle: "Progress") {
            ScreenHeader(contextLabel: "Player · \(user.displayName)", title: "Your progress")

            CardView {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Text("Level \(user.level) · \(LevelSystem.title(forLevel: user.level))")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                    ProgressBarView(value: LevelSystem.progressInLevel(fromTotalXP: user.totalXP))
                    Text(xpText)
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    if prestige > 0 {
                        Label("Prestige \(prestige)", systemImage: "star.circle.fill")
                            .font(MAFont.caption.weight(.semibold))
                            .foregroundStyle(Color.ma.general)
                    }
                }
            }
            .accessibilityElement(children: .combine)

            challengeCard

            VStack(alignment: .leading, spacing: MASpacing.md) {
                RoomSectionHeader(title: "Achievement badges")
                NavigationLink(value: ProgressRoute.badges) {
                    CardView(fill: Color.ma.bgSurface) {
                        VStack(alignment: .leading, spacing: MASpacing.sm) {
                            Text("\(model.earnedCount) of \(BadgeID.allCases.count) earned")
                                .font(MAFont.rowTitle)
                                .foregroundStyle(Color.ma.textPrimary)
                            HStack(spacing: MASpacing.sm) {
                                ForEach(model.badges.filter(\.isEarned)) { BadgeIcon(progress: $0, size: 40) }
                            }
                            if let next = model.nextBadge {
                                Text("Next badge: \(next.badge.title) · \(next.current)/\(next.target)")
                                    .font(MAFont.caption)
                                    .foregroundStyle(Color.ma.textLink)
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: MASpacing.md) {
                HStack {
                    RoomSectionHeader(title: "Recent history")
                    NavigationLink(value: ProgressRoute.history) {
                        Text("View all")
                            .font(MAFont.caption.weight(.medium))
                            .foregroundStyle(Color.ma.textLink)
                            .frame(minHeight: MASize.hitTarget)
                    }
                }
                VStack(spacing: MASpacing.sm) {
                    ForEach(model.history.prefix(3)) { entry in
                        NavigationLink(value: ProgressRoute.game(entry)) { HistoryRow(entry: entry) }
                            .buttonStyle(.plain)
                    }
                }
            }

            NavigationLink(value: BotRoute.history) {
                ListRow(title: "Bot practice history", detail: "Your matches against Atlas",
                        icon: "cpu", tint: Color.ma.creativity, trailing: "View")
            }
            .buttonStyle(.plain)
        }
        .onAppear {
            Task { session.addXP(await model.load()) }
        }
    }

    private var prestige: Int { BadgeEvaluator.prestige(totalXP: user.totalXP) }
    private var isTopLevel: Bool { user.level >= LevelSystem.thresholds.count }

    // At the top level the xp goes towards the next prestige star instead.
    private var xpText: String {
        guard isTopLevel else {
            return "\(user.totalXP.formatted()) XP · \(LevelSystem.xpToNextLevel(fromTotalXP: user.totalXP).formatted()) XP to Level \(user.level + 1)"
        }
        let top = LevelSystem.thresholds.last ?? 0
        let next = top + (prestige + 1) * BadgeEvaluator.xpPerPrestige
        return "\(user.totalXP.formatted()) XP · \((next - user.totalXP).formatted()) XP to Prestige \(prestige + 1)"
    }

    private var challengeCard: some View {
        let challenge = model.challenge
        return VStack(alignment: .leading, spacing: MASpacing.md) {
            RoomSectionHeader(title: "Weekly challenge")
            CardView(fill: challenge.isComplete ? Color.ma.bgSelected : Color.ma.bgSurface) {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Label(challenge.title, systemImage: challenge.isComplete ? "checkmark.seal.fill" : "flag.checkered")
                        .font(MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textPrimary)
                    ProgressBarView(value: Double(challenge.progress) / Double(challenge.target))
                    Text(challenge.isComplete
                         ? "Done! +\(BadgeEvaluator.WeeklyChallenge.rewardXP) XP added. A new challenge starts Monday."
                         : "\(challenge.progress)/\(challenge.target) · Reward +\(BadgeEvaluator.WeeklyChallenge.rewardXP) XP")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

// A badge tile. Locked badges show a lock icon and the word "Locked", not just a faded colour.
struct BadgeIcon: View {
    let progress: BadgeProgress
    var size: CGFloat = 48

    var body: some View {
        Image(systemName: progress.isEarned ? progress.badge.icon : "lock.fill")
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(progress.isEarned ? Color.ma.textOnPrimary : Color.ma.textMuted)
            .frame(width: size, height: size)
            .background(progress.isEarned ? Color.ma.accent : Color.ma.bgSelected)
            .clipShape(Circle())
            .accessibilityLabel("\(progress.badge.title), \(progress.isEarned ? "earned" : "locked")")
    }
}

// One past game in a list.
struct HistoryRow: View {
    let entry: HistoryEntry

    var body: some View {
        HStack(spacing: MASpacing.md) {
            Image(systemName: entry.mode.icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.ma.textOnPrimary)
                .frame(width: MASize.iconTile, height: MASize.iconTile)
                .background(entry.category.color)
                .clipShape(RoundedRectangle(cornerRadius: MARadius.tile, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Text("\(entry.placement) · \(entry.correct)/\(entry.total) correct · +\(entry.xp) XP")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                Text(entry.date.formatted(.relative(presentation: .named)))
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            Spacer()
            if entry.isPersonalBest {
                Label("Personal best", systemImage: "star.fill")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(Color.ma.general)
                    .labelStyle(.iconOnly)
                    .accessibilityLabel("Personal best")
            }
        }
        .padding(MASpacing.md)
        .background(Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(Color.ma.borderInk, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}

#Preview("Progress · dark") {
    NavigationStack { ProgressHomeView().progressDestinations().botDestinations() }
        .environment({
            let store = SessionStore()
            store.debugSignIn(as: SeedData.player)
            return store
        }())
        .preferredColorScheme(.dark)
}

#Preview("Progress · light") {
    NavigationStack { ProgressHomeView().progressDestinations().botDestinations() }
        .environment(SessionStore())
        .preferredColorScheme(.light)
}
