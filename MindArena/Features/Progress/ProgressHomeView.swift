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
    private(set) var state: LoadState = .loading

    enum LoadState { case loading, ready, failed }

    private let service: ProgressServiceProtocol

    init(service: ProgressServiceProtocol? = nil) {
        self.service = service ?? FirestoreProgressService()
    }

    var week: WeekSummary { WeekSummary(history: history) }
    var ranked: [HistoryEntry] { history.filter { !$0.mode.isPractice } }
    var practice: [HistoryEntry] { history.filter(\.mode.isPractice) }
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
        guard await refresh() else { return 0 }
        let championXP = await service.claimChampionRewards()
        // The prize adds a badge and a history entry.
        if championXP > 0 { await refresh() }
        return championXP
    }

    func savedXP() async -> Int? { await service.totalXP() }

    // Keeps what is already on screen if a later refresh fails.
    @discardableResult
    private func refresh() async -> Bool {
        if state == .failed { state = .loading }
        do {
            let badges = try await service.badges()
            history = try await service.history()
            self.badges = badges
            state = .ready
            return true
        } catch {
            if state != .ready { state = .failed }
            return false
        }
    }
}

// Shown instead of the content while it loads, or with a retry when it couldn't.
struct ProgressStatusView: View {
    let state: ProgressViewModel.LoadState
    let onRetry: () -> Void

    var body: some View {
        if state == .failed {
            VStack(spacing: MASpacing.sm) {
                EmptyStateView(icon: "wifi.exclamationmark", title: "Couldn't load your progress",
                               message: "Check your connection and try again. Nothing is lost.")
                PrimaryButton("Try again", icon: "arrow.clockwise", action: onRetry)
            }
        } else {
            ProgressView("Loading your progress…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, MASpacing.xl)
        }
    }
}

// Two columns on iPad only. iPhones keep one column, also in landscape.
struct PadColumns<Leading: View, Trailing: View>: View {
    @ViewBuilder let leading: () -> Leading
    @ViewBuilder let trailing: () -> Trailing
    @Environment(\.isPadLayout) private var isPad

    var body: some View {
        if isPad {
            SideBySide(leading: leading, trailing: trailing)
        } else {
            leading()
            trailing()
        }
    }
}

extension EnvironmentValues {
    // Large iPhones are also "regular" wide in landscape, but never regular in both ways.
    var isPadLayout: Bool { horizontalSizeClass == .regular && verticalSizeClass == .regular }
}

struct ProgressHomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.isPadLayout) private var isPad
    @State private var model = ProgressViewModel()

    private var user: AppUser { session.currentUser ?? SeedData.player }

    var body: some View {
        RoomScreen(navigationTitle: "Progress", isWide: isPad) {
            ScreenHeader(contextLabel: "Player · \(user.displayName)", title: "Your progress")

            LevelUpCard()

            if model.state == .ready {
                PadColumns {
                    levelCard
                    challengeCard
                    badgesCard
                } trailing: {
                    recentGames("Ranked matches", games: model.ranked, icon: "trophy",
                                empty: "No ranked matches yet", hint: "Join a room or a tournament. Only these count for wins and the weekly rank.")
                    recentGames("Practice", games: model.practice, icon: "figure.mind.and.body",
                                empty: "No practice yet", hint: "Play Atlas or a mini-game to earn XP and badges.")

                    NavigationLink(value: BotRoute.history) {
                        ListRow(title: "Bot practice history", detail: "Your matches against Atlas",
                                icon: "cpu", tint: Color.ma.creativity, trailing: "View")
                    }
                    .buttonStyle(.plain)
                }
            } else {
                levelCard
                ProgressStatusView(state: model.state) { load() }
            }
        }
        .onAppear { load() }
    }

    private func load() {
        Task {
            let championXP = await model.load()
            // The weekly challenge adds xp too, so the level card follows the saved total.
            if let saved = await model.savedXP() {
                session.addXP(saved - user.totalXP)
            } else {
                session.addXP(championXP)
            }
        }
    }

    private var levelCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                HStack(spacing: MASpacing.md) {
                    LevelBadge(reward: LevelSystem.reward(forLevel: user.level), size: 44)
                    Text("Level \(user.level) · \(LevelSystem.title(forLevel: user.level))")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                }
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
    }

    private var badgesCard: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            RoomSectionHeader(title: "Achievement badges")
            NavigationLink(value: ProgressRoute.badges) {
                CardView(fill: Color.ma.bgSurface) {
                    VStack(alignment: .leading, spacing: MASpacing.sm) {
                        Text("\(model.earnedCount) of \(BadgeID.allCases.count) earned")
                            .font(MAFont.rowTitle)
                            .foregroundStyle(Color.ma.textPrimary)
                        // Wraps to a new line, all 12 badges don't fit in one row.
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 40, maximum: 40), spacing: MASpacing.sm)],
                                  alignment: .leading, spacing: MASpacing.sm) {
                            ForEach(model.badges.filter(\.isEarned)) { BadgeIcon(progress: $0, size: 40) }
                        }
                        if let next = model.nextBadge {
                            Text("Next badge: \(next.badge.title) · \(next.current)/\(next.target)")
                                .font(MAFont.caption)
                                .foregroundStyle(Color.ma.textLink)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityHint("Shows all badges")
            }
            .buttonStyle(.plain)
        }
    }

    // The last 3 games of one kind, so practice and ranked never mix.
    private func recentGames(_ title: String, games: [HistoryEntry], icon: String,
                             empty: String, hint: String) -> some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            HStack {
                RoomSectionHeader(title: title)
                if !games.isEmpty {
                    NavigationLink(value: ProgressRoute.history) {
                        Text("View all")
                            .font(MAFont.caption.weight(.medium))
                            .foregroundStyle(Color.ma.textLink)
                            .frame(minHeight: MASize.hitTarget)
                    }
                    .accessibilityLabel("View all, \(title)")
                }
            }
            if games.isEmpty {
                EmptyStateView(icon: icon, title: empty, message: hint)
            } else {
                VStack(spacing: MASpacing.sm) {
                    ForEach(games.prefix(3)) { entry in
                        NavigationLink(value: ProgressRoute.game(entry)) { HistoryRow(entry: entry) }
                            .buttonStyle(.plain)
                    }
                }
            }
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
    @Environment(\.dynamicTypeSize) private var typeSize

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
                Text(entry.isReward ? "\(entry.placement) · +\(entry.xp) XP"
                     : "\(entry.placement) · \(entry.correct)/\(entry.total) correct · +\(entry.xp) XP")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                Text(entry.date.formatted(.relative(presentation: .named)))
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                // Under the text when it's very large, so they don't squeeze it.
                if typeSize.isAccessibilitySize { HStack { marks } }
            }
            Spacer()
            if !typeSize.isAccessibilitySize { marks }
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

    // A crown for a win and a star for a personal best.
    @ViewBuilder
    private var marks: some View {
        if entry.isWin {
            Image(systemName: "crown.fill")
                .foregroundStyle(Color.ma.general)
                .accessibilityLabel("Win")
        }
        if entry.isPersonalBest {
            Label("Personal best", systemImage: "star.fill")
                .font(MAFont.caption.weight(.semibold))
                .foregroundStyle(Color.ma.general)
                .labelStyle(.iconOnly)
                .accessibilityLabel("Personal best")
        }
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
