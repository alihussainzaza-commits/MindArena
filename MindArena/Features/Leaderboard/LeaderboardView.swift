//
//  LeaderboardView.swift
//  MindArena
//
//  Created by Hamza Rasheed on 04/12/2026.
//

import SwiftUI

// Loads the ranking for the chosen tab and category.
@MainActor
@Observable
final class LeaderboardViewModel {
    var scope: LeaderboardScope = .weekly
    var category: CategoryToken?
    private(set) var entries: [LeaderboardEntry] = []
    private(set) var mine: MyRanking?

    private let service: QuizServiceProtocol

    init(service: QuizServiceProtocol? = nil) {
        self.service = service ?? FirestoreQuizService()
    }

    var categoryName: String {
        guard let category else { return "All categories" }
        return SeedData.categories.first { $0.token == category }?.name ?? category.rawValue.capitalized
    }

    func load() async {
        entries = await service.leaderboard(scope: scope, category: category)
        mine = await service.myRanking(scope: scope, category: category)
    }
}

struct LeaderboardView: View {
    @State private var model = LeaderboardViewModel()
    // Optional so the previews work without a signed-in session.
    @Environment(SessionStore.self) private var session: SessionStore?

    private var myName: String { session?.currentUser?.displayName ?? SeedData.player.displayName }

    var body: some View {
        @Bindable var model = model
        RoomScreen(navigationTitle: "Leaderboard") {
            ScreenHeader(contextLabel: "Player · Competition", title: "The leaderboard")

            SegmentedTabs(options: LeaderboardScope.allCases, titleFor: \.title, selection: $model.scope)

            if let mine = model.mine { myCard(mine) }

            HStack {
                RoomSectionHeader(title: model.scope == .friends ? "Friend group" : "Top players")
                Spacer()
                Menu {
                    Button("All categories") { model.category = nil }
                    ForEach(SeedData.categories, id: \.token) { category in
                        Button(category.name) { model.category = category.token }
                    }
                } label: {
                    Label(model.categoryName, systemImage: "line.3.horizontal.decrease.circle")
                        .font(MAFont.caption.weight(.semibold))
                        .foregroundStyle(Color.ma.textLink)
                        .frame(minHeight: MASize.hitTarget)
                }
                .accessibilityLabel("Filter by category, \(model.categoryName)")
            }

            if model.entries.isEmpty {
                EmptyStateView(icon: "chart.bar", title: "No rankings yet",
                               message: "Play a multiplayer match to appear here.")
            } else {
                VStack(spacing: MASpacing.sm) {
                    ForEach(model.entries) { LeaderboardRow(entry: $0) }
                }
            }

            footer
        }
        .task(id: "\(model.scope)-\(model.category?.rawValue ?? "all")") { await model.load() }
    }

    private func myCard(_ mine: MyRanking) -> some View {
        CardView(fill: Color.ma.bgSelected) {
            VStack(alignment: .leading, spacing: MASpacing.xs) {
                Text(model.scope == .allTime ? "Your all-time position" : (model.scope == .friends ? "Your friend-group position" : "Your position"))
                    .font(MAFont.contextLabel)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.ma.textMuted)
                Text(mine.xp > 0 ? "#\(mine.rank)  \(myName) (you)" : "\(myName) (you) · not ranked yet")
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textPrimary)
                Text("\(mine.xp.formatted()) XP\(mine.placesGained > 0 ? " · ↑\(mine.placesGained) places" : "")")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                if mine.xp > 0 && mine.rank > 1 {
                    Text("\(mine.xpToNext.formatted()) XP to reach #\(mine.rank - 1). Keep going!")
                        .font(MAFont.caption.weight(.semibold))
                        .foregroundStyle(Color.ma.textLink)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var footer: some View {
        if model.scope == .weekly {
            InfoNote(text: "Week of \(Date.now.weekRangeText) · Resets at midnight on Sunday.", icon: "clock")
        } else if model.scope == .allTime {
            InfoNote(text: "Every completed ranked match contributes. Updated after each match.", icon: "clock")
        } else {
            InfoNote(text: "Only accepted friends are included.", icon: "person.2")
        }
        if model.category != nil {
            InfoNote(text: "Category rankings use all the XP earned in \(model.categoryName).", icon: "line.3.horizontal.decrease.circle")
        }
        InfoNote(text: "Ranked by multiplayer and tournament XP. Bot practice is excluded.", icon: "info.circle")
    }
}

// One ranked player. The rank is text, so top places don't rely on colour.
struct LeaderboardRow: View {
    let entry: LeaderboardEntry

    var body: some View {
        HStack(spacing: MASpacing.md) {
            Text("\(entry.rank)")
                .font(MAFont.section.monospacedDigit())
                .foregroundStyle(entry.rank <= 3 ? Color.ma.textLink : Color.ma.textMuted)
                .frame(width: 28)
            if entry.rank == 1 {
                Image(systemName: "crown.fill")
                    .foregroundStyle(Color.ma.general)
                    .accessibilityLabel("First place")
            }
            AvatarInitials(name: entry.name, size: 36, tint: entry.isCurrentUser ? Color.ma.primary : Color.ma.reasoning)
            Text(entry.isCurrentUser ? "\(entry.name) (you)" : entry.name)
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textPrimary)
            Spacer()
            Text("\(entry.xp.formatted()) XP")
                .font(MAFont.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(Color.ma.textMuted)
        }
        .padding(MASpacing.md)
        .background(entry.isCurrentUser ? Color.ma.bgSelected : Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(entry.isCurrentUser ? Color.ma.primary : Color.ma.borderInk, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Rank \(entry.rank), \(entry.name)\(entry.isCurrentUser ? ", you" : ""), \(entry.xp) XP")
    }
}

#Preview("Leaderboard · dark") {
    NavigationStack { LeaderboardView() }
        .preferredColorScheme(.dark)
}

#Preview("Leaderboard · light") {
    NavigationStack { LeaderboardView() }
        .preferredColorScheme(.light)
}
