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
    @State private var model = ProgressViewModel()

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: sizeClass == .regular ? 200 : 150), spacing: MASpacing.md)]
    }

    var body: some View {
        RoomScreen(navigationTitle: "Badges") {
            ScreenHeader(contextLabel: "Player · Achievements",
                         title: "Small wins. Big progress.",
                         subtitle: "\(model.earnedCount) of \(BadgeID.allCases.count) earned")

            LazyVGrid(columns: columns, spacing: MASpacing.md) {
                ForEach(model.badges) { BadgeCard(progress: $0) }
            }

            InfoNote(text: "Keep going after a badge: 3 times the goal makes it Silver and 5 times makes it Gold.",
                     icon: "medal")

            InfoNote(text: "Badges celebrate progress; they do not unlock competitive advantages. Practice can earn Quick Thinker, Curious Mind, Perfect Round, Memory Master, Logic Expert and Explorer. Win badges require multiplayer.",
                     icon: "info.circle")
        }
        .task { await model.load() }
    }
}

private struct BadgeCard: View {
    let progress: BadgeProgress

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.sm) {
            HStack {
                BadgeIcon(progress: progress, size: 44)
                Spacer()
                Text(statusText)
                    .font(MAFont.contextLabel)
                    .textCase(.uppercase)
                    .foregroundStyle(progress.isEarned ? Color.ma.textCorrect : Color.ma.textMuted)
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
        .frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
        .background(progress.isEarned ? Color.ma.bgSelected : Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.lg, style: .continuous)
                .stroke(Color.ma.borderInk, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    private var tier: BadgeTier? { BadgeEvaluator.tier(for: progress.badge, count: progress.current) }
    private var nextGoal: Int? { BadgeEvaluator.nextTierTarget(for: progress.badge, count: progress.current) }

    // Badges with tiers show Bronze, Silver or Gold once earned.
    private var statusText: String {
        guard let tier else { return "Locked" }
        return BadgeEvaluator.hasTiers(progress.badge) ? tier.title : "Earned"
    }

    private var nextTierName: String {
        tier == .bronze ? BadgeTier.silver.title : BadgeTier.gold.title
    }
}

// MARK: - Full history

struct MatchHistoryView: View {
    @State private var model = ProgressViewModel()
    @State private var showPractice = true

    private var visible: [HistoryEntry] {
        showPractice ? model.history : model.history.filter { !$0.mode.isPractice }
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
        RoomScreen(navigationTitle: "History") {
            ScreenHeader(contextLabel: "Player · History", title: "Your arena history")

            if let week = model.week {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    RoomSectionHeader(title: "This week at a glance")
                    HStack(spacing: MASpacing.sm) {
                        MetricTile(value: "\(week.matches)", label: "Matches", icon: "gamecontroller")
                        MetricTile(value: "\(week.winRate)%", label: "Win rate", icon: "trophy")
                        MetricTile(value: "\(week.accuracy)%", label: "Accuracy", icon: "target")
                    }
                }
            }

            Toggle("Show bot practice", isOn: $showPractice)
                .font(MAFont.body)
                .foregroundStyle(Color.ma.textPrimary)
                .tint(Color.ma.primary)

            VStack(alignment: .leading, spacing: MASpacing.sm) {
                RoomSectionHeader(title: "All matches")
                if visible.isEmpty {
                    EmptyStateView(icon: "clock", title: "No matches yet")
                } else {
                    ForEach(visible) { entry in
                        NavigationLink(value: ProgressRoute.game(entry)) { HistoryRow(entry: entry) }
                            .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: MASpacing.sm) {
                RoomSectionHeader(title: "Your learning profile")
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
        .task { await model.load() }
    }
}

// MARK: - Past game

struct PastGameDetailsView: View {
    let entry: HistoryEntry
    @State private var review = MatchResultsViewModel(room: BotFlowView.practiceRoom)
    @State private var showReview = false

    var body: some View {
        RoomScreen(navigationTitle: "Recap") {
            ScreenHeader(contextLabel: "Player · \(entry.mode.title)",
                         title: "\(entry.title) recap",
                         subtitle: "\(entry.placement) · \(entry.date.formatted(date: .abbreviated, time: .shortened))")

            HStack(spacing: MASpacing.sm) {
                MetricTile(value: entry.points.formatted(), label: "Points", icon: "star")
                MetricTile(value: "\(entry.correct)/\(entry.total)", label: "Correct", icon: "checkmark")
                MetricTile(value: "+\(entry.xp)", label: "XP", icon: "bolt")
            }

            InfoNote(text: "Your best skill: number sequences. Try logic puzzles next to improve your accuracy.",
                     icon: "lightbulb")

            if !entry.standings.isEmpty {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    RoomSectionHeader(title: "Final standings")
                    ForEach(entry.standings) { StandingRow(standing: $0) }
                }
            }

            VStack(spacing: MASpacing.sm) {
                SecondaryButton("Review answers and explanations", icon: "list.bullet.clipboard") { showReview = true }
                if entry.mode == .multiplayer, let rival = entry.standings.first(where: { !$0.isCurrentUser }) {
                    ShareLink(item: "Rematch on MindArena? I'm ready for \(entry.title) again.") {
                        ButtonLabel(title: "Invite \(rival.name.split(separator: " ").first.map(String.init) ?? rival.name) for a rematch",
                                    icon: "person.badge.plus", style: .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationDestination(isPresented: $showReview) { AnswerReviewView(model: review) }
        .task { await review.load() }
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
