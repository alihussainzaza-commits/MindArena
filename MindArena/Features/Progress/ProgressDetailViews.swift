//
//  ProgressDetailViews.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import SwiftUI

// MARK: - Badges

struct BadgesView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.isPadLayout) private var isPad
    @State private var model = ProgressViewModel()
    @Environment(SessionStore.self) private var session: SessionStore?

    private var level: Int { session?.currentUser?.level ?? 1 }

    private var columns: [GridItem] {
        // One badge per row when the text is very large.
        if typeSize.isAccessibilitySize { return [GridItem(.flexible())] }
        return [GridItem(.adaptive(minimum: sizeClass == .regular ? 200 : 150), spacing: MASpacing.md)]
    }

    var body: some View {
        RoomScreen(navigationTitle: "Badges", isWide: isPad) {
            ScreenHeader(title: "Badges",
                         subtitle: model.state == .ready ? "\(model.earnedCount) of \(BadgeID.allCases.count) earned" : nil)

            if model.state == .ready {
                TierCounts(badges: model.badges)
                LazyVGrid(columns: columns, spacing: MASpacing.md) {
                    ForEach(model.badges) { BadgeCard(progress: $0) }
                }

                // Shown together with the badges above. On their own first, they made the page open halfway down.
                RoomSectionHeader(title: "Level badges · \(level) of \(LevelReward.allCases.count)")
                LazyVGrid(columns: columns, spacing: MASpacing.md) {
                    ForEach(LevelReward.allCases) { LevelBadgeCard(reward: $0, isEarned: $0.isUnlocked(atLevel: level)) }
                }

                InfoNote(text: "Win badges need multiplayer.",
                         icon: "info.circle")
            } else {
                ProgressStatusView(state: model.state) { Task { await model.load() } }
            }
        }
        .task { await model.load() }
    }
}

// How many badges are bronze, silver and gold, and what each colour needs.
private struct TierCounts: View {
    let badges: [BadgeProgress]

    var body: some View {
        AdaptiveStack(spacing: MASpacing.sm) {
            ForEach(BadgeTier.allCases, id: \.self) { tier in
                VStack(spacing: 2) {
                    Label("\(badges.filter { $0.tier == tier }.count)", systemImage: "medal.fill")
                        .font(MAFont.section)
                    Text(tier.title)
                        .font(MAFont.rowTitle)
                    Text(tier == .bronze ? "The goal" : "\(tier.rawValue)× the goal")
                        .font(MAFont.caption)
                }
                .foregroundStyle(Color.ma.textOnPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, MASpacing.md)
                .cardSurface(tier.color, edge: tier.edge)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

// The badge of one level, with the xp it needs.
private struct LevelBadgeCard: View {
    let reward: LevelReward
    let isEarned: Bool

    var body: some View {
        HStack(spacing: MASpacing.sm) {
            LevelBadge(reward: reward, size: 44, isUnlocked: isEarned)
            VStack(alignment: .leading, spacing: 2) {
                Text(reward.title)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Text(isEarned ? "Level \(reward.level)" : "\(reward.xpNeeded.formatted()) XP")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            Spacer(minLength: 0)
        }
        .padding(MASpacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .cardSurface(isEarned ? Color.ma.bgSelected : Color.ma.bgSurface, radius: MARadius.lg)
        .accessibilityElement(children: .combine)
    }
}

private struct BadgeCard: View {
    let progress: BadgeProgress

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.sm) {
            HStack {
                BadgeIcon(badge: progress.badge, tier: tier, size: 48)
                Spacer()
                Text(statusText)
                    .font(MAFont.contextLabel)
                    .textCase(.uppercase)
                    .foregroundStyle(tier == nil ? Color.ma.textMuted : Color.ma.textOnPrimary)
                    .padding(.horizontal, tier == nil ? 0 : MASpacing.sm)
                    .padding(.vertical, 4)
                    .background(tier?.color ?? .clear, in: Capsule())
            }
            Text(progress.badge.title)
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textPrimary)
            Text(progress.badge.requirement)
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            // Before bronze it counts to the badge, after that to the next tier.
            if let goal = nextGoal, goal > 1 {
                ProgressBarView(value: Double(progress.current) / Double(goal))
                Text("\(progress.current)/\(goal)\(progress.isEarned ? " to \(nextTierName)" : "")")
                    .font(MAFont.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Color.ma.textMuted)
            }
        }
        .padding(MASpacing.md)
        .frame(maxWidth: .infinity, minHeight: 170, maxHeight: .infinity, alignment: .topLeading)
        .cardSurface(tier?.tint ?? Color.ma.bgSurface, radius: MARadius.lg, edge: tier?.edge ?? Color.ma.edge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(progress.badge.title), \(statusText)")
        .accessibilityValue(nextGoal.map { "\(progress.current) of \($0)" } ?? "Complete")
        .accessibilityHint(progress.badge.requirement)
    }

    private var tier: BadgeTier? { progress.tier }
    private var nextGoal: Int? { BadgeEvaluator.nextTierTarget(for: progress.badge, count: progress.current) }

    private var statusText: String { tier?.title ?? "Locked" }

    private var nextTierName: String {
        tier == .bronze ? BadgeTier.silver.title : BadgeTier.gold.title
    }
}

// MARK: - Full history

struct MatchHistoryView: View {
    @Environment(\.isPadLayout) private var isPad
    @State private var model = ProgressViewModel()
    @State private var filter: Filter = .all

    enum Filter: String, CaseIterable {
        case all, ranked, practice
        var title: String { rawValue.capitalized }
    }

    // Accuracy per category across all history, for the learning profile.
    private var profile: [(name: String, accuracy: Int)] {
        SeedData.categories.compactMap { category in
            let games = model.history.filter { $0.category == category.token }
            let total = games.reduce(0) { $0 + $1.total }
            guard total > 0 else { return nil }
            let correct = games.reduce(0) { $0 + $1.correct }
            return (category.name, Int((Double(correct) / Double(total) * 100).rounded()))
        }
    }

    var body: some View {
        RoomScreen(navigationTitle: "History", isWide: isPad) {
            ScreenHeader(title: "History")

            if model.state != .ready {
                ProgressStatusView(state: model.state) { Task { await model.load() } }
            } else if model.history.isEmpty {
                EmptyStateView(icon: "clock", title: "No games yet",
                               message: "Play a game first.")
            } else if isPad {
                SideBySide {
                    weekSection
                    profileSection
                } trailing: {
                    gamesSection
                }
            } else {
                weekSection
                gamesSection
                profileSection
            }
        }
        .task { await model.load() }
    }

    private var weekSection: some View {
        let week = model.week
        return VStack(alignment: .leading, spacing: MASpacing.sm) {
            RoomSectionHeader(title: "Ranked this week")
            AdaptiveStack(spacing: MASpacing.sm) {
                MetricTile(value: "\(week.rankedMatches)", label: "Games", icon: "gamecontroller")
                MetricTile(value: "\(week.winRate)%", label: "Win rate", icon: "trophy")
                MetricTile(value: "\(week.rankedAccuracy)%", label: "Accuracy", icon: "target")
            }
            RoomSectionHeader(title: "Practice this week")
                .padding(.top, MASpacing.sm)
            AdaptiveStack(spacing: MASpacing.sm) {
                MetricTile(value: "\(week.practiceGames)", label: "Games", icon: "cpu")
                MetricTile(value: "+\(week.practiceXP)", label: "XP", icon: "bolt")
                MetricTile(value: "\(week.practiceAccuracy)%", label: "Accuracy", icon: "target")
            }
            Text("Practice doesn't change your rank.")
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
        }
    }

    @ViewBuilder
    private var gamesSection: some View {
        SegmentedTabs(options: Filter.allCases, titleFor: \.title, selection: $filter)
        if filter != .practice {
            games("Ranked games", model.ranked, empty: "No ranked games yet")
        }
        if filter != .ranked {
            games("Practice and friend matches", model.practice, empty: "No practice games yet")
        }
    }

    private func games(_ title: String, _ entries: [HistoryEntry], empty: String) -> some View {
        VStack(alignment: .leading, spacing: MASpacing.sm) {
            RoomSectionHeader(title: title)
            if entries.isEmpty {
                EmptyStateView(icon: "clock", title: empty, showsAtlas: false)
            } else {
                ForEach(entries) { entry in
                    NavigationLink(value: ProgressRoute.game(entry)) { HistoryRow(entry: entry) }
                        .buttonStyle(.pressable)
                }
            }
        }
    }

    private var profileSection: some View {
        VStack(alignment: .leading, spacing: MASpacing.sm) {
            RoomSectionHeader(title: "Accuracy")
            ForEach(profile, id: \.name) { item in
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    HStack {
                        Text(item.name).font(MAFont.rowTitle).foregroundStyle(Color.ma.textPrimary)
                        Spacer()
                        Text("\(item.accuracy)%").font(MAFont.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Color.ma.textMuted)
                    }
                    ProgressBarView(value: Double(item.accuracy) / 100)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

// MARK: - Past game

struct PastGameDetailsView: View {
    let entry: HistoryEntry
    // Only room matches keep their answers, so it stays nil for the rest.
    @State private var review: MatchResultsViewModel?
    @State private var showReview = false

    var body: some View {
        RoomScreen(navigationTitle: "Recap") {
            ScreenHeader(contextLabel: entry.mode.title, title: entry.title,
                         subtitle: "\(entry.placement) · \(entry.date.formatted(date: .abbreviated, time: .shortened))")

            AdaptiveStack(spacing: MASpacing.sm) {
                if !entry.isReward {
                    MetricTile(value: entry.points.formatted(), label: "Points", icon: "star")
                    MetricTile(value: "\(entry.correct)/\(entry.total)", label: "Correct", icon: "checkmark")
                }
                if entry.mode != .friendly {
                    MetricTile(value: "+\(entry.xp)", label: "XP", icon: "bolt")
                }
            }

            InfoNote(text: tip, icon: "lightbulb")

            if !entry.standings.isEmpty {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    RoomSectionHeader(title: "Ranking")
                    ForEach(entry.standings) { StandingRow(standing: $0) }
                }
            }

            VStack(spacing: MASpacing.sm) {
                if review != nil {
                    SecondaryButton("Review answers", icon: "list.bullet.clipboard") { showReview = true }
                }
                if entry.mode == .multiplayer || entry.mode == .friendly, let rival = entry.standings.first(where: { !$0.isCurrentUser }) {
                    ShareLink(item: "Rematch on MindArena? I'm ready for \(entry.title) again.") {
                        ButtonLabel(title: "Invite \(rival.name.split(separator: " ").first.map(String.init) ?? rival.name)",
                                    icon: "person.badge.plus", style: .secondary)
                    }
                    .buttonStyle(.pressable)
                }
            }
        }
        .navigationDestination(isPresented: $showReview) {
            if let review { AnswerReviewView(model: review) }
        }
        .task { await loadReview() }
    }

    // The history entry of a room match has the room's id.
    private func loadReview() async {
        guard review == nil, !entry.mode.isPractice, !entry.isReward else { return }
        let service = FirestoreRoomService()
        guard let room = await service.room(withID: entry.id) else { return }
        let answers = await service.answerReview(for: room)
        if !answers.isEmpty { review = MatchResultsViewModel(room: room, review: answers) }
    }

    private var tip: String {
        if entry.isReward { return "You won the tournament and the Campus Champion badge." }
        if entry.mode == .friendly { return "\(entry.accuracy)% correct. \(GameRoom.friendlyNote)" }
        let rank = entry.mode.isPractice ? "Practice, so your rank didn't change."
            : "This XP counts for your weekly rank."
        return "\(entry.accuracy)% correct. \(rank)"
    }
}

#Preview("Badges · dark") {
    NavigationStack { BadgesView() }
        .preferredColorScheme(.dark)
}

#Preview("History · light") {
    NavigationStack { MatchHistoryView().progressDestinations() }
        .preferredColorScheme(.light)
}

#Preview("Past game · dark") {
    NavigationStack { PastGameDetailsView(entry: SeedData.historyEntries[0]) }
        .preferredColorScheme(.dark)
}
