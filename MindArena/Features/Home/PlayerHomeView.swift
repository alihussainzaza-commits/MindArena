//
//  PlayerHomeView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Screens the player home can push to.
enum HomeRoute: Hashable {
    case category(Category)
    case levelsInfo
    case miniGame(MiniGameKind, Difficulty)
    case quiz(QuizSummary, Difficulty)
}

// The player's main screen: their level card, the game modes, the categories
// grid and the next event.
struct PlayerHomeView: View {
    @Environment(SessionStore.self) private var session
    @State private var nextEvent: Tournament?
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var model = CatalogViewModel()

    private var user: AppUser { session.currentUser ?? SeedData.player }

    // Wider tiles on iPad, narrower on iPhone.
    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: sizeClass == .regular ? 220 : 150), spacing: MASpacing.md)]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.xl) {
                LevelUpCard()

                welcomeCard

                section("Game modes") {
                    VStack(spacing: MASpacing.sm) {
                        NavigationLink(value: RoomRoute.browser) {
                            ListRow(title: "Multiplayer",
                                    detail: "Compete live in a quiz room",
                                    icon: "person.2", tint: Color.ma.reasoning, trailing: "Play")
                        }
                        NavigationLink(value: BotRoute.setup) {
                            ListRow(title: "Bot opponent · Atlas",
                                    detail: "Practice against the adaptive AI rival",
                                    icon: "cpu", tint: Color.ma.creativity, trailing: "Play")
                        }
                        NavigationLink(value: TournamentRoute.listing) {
                            ListRow(title: "Tournaments",
                                    detail: "Join a knockout and climb the bracket",
                                    icon: "trophy", tint: Color.ma.general, trailing: "View")
                        }
                    }
                    .buttonStyle(.plain)
                }

                section("Practice by category") {
                    LazyVGrid(columns: columns, spacing: MASpacing.md) {
                        ForEach(model.categories) { category in
                            NavigationLink(value: HomeRoute.category(category)) {
                                CategoryTile(category: category)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if let nextEvent {
                    NavigationLink(value: nextEvent.isRegistered ? TournamentRoute.details(nextEvent) : .registration(nextEvent)) {
                        nextEventCard(nextEvent)
                    }
                    .buttonStyle(.plain)
                }

            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Play")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: HomeRoute.self) { destination(for: $0) }
        .roomDestinations()
        .tournamentDestinations()
        .botDestinations()
        .task { await model.loadCategories() }
        .task { await session.refreshWeeklyRank() }
        .task { nextEvent = await Self.findNextEvent() }
    }

    // MARK: Pieces of the screen

    private var welcomeCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                HStack(spacing: MASpacing.md) {
                    AvatarInitials(name: user.displayName, size: 52, tint: user.avatarTint,
                                   hasGoldRing: user.has(.mastermind))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(user.role.displayName) · \(user.displayName)".uppercased())
                            .font(MAFont.contextLabel)
                            .foregroundStyle(Color.ma.textMuted)
                        Text("Level \(user.level) · \(LevelSystem.title(forLevel: user.level))")
                            .font(MAFont.section)
                            .foregroundStyle(Color.ma.textPrimary)
                    }
                    Spacer()
                    LevelBadge(reward: LevelSystem.reward(forLevel: user.level), size: 44)
                }
                ProgressBarView(value: LevelSystem.progressInLevel(fromTotalXP: user.totalXP))
                HStack {
                    Text("\(user.totalXP.formatted()) XP")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    Spacer()
                    let toNext = LevelSystem.xpToNextLevel(fromTotalXP: user.totalXP)
                    if toNext > 0 {
                        Text("\(toNext.formatted()) XP to Level \(user.level + 1)")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                    }
                }
                if user.level < LevelReward.allCases.count {
                    let next = LevelSystem.reward(forLevel: user.level + 1)
                    Label("Level \(next.level) unlocks: \(next.unlockTitle)", systemImage: "lock")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textPrimary)
                }
                HStack(spacing: MASpacing.md) {
                    Label(user.weeklyRank > 0 ? "Weekly rank #\(user.weeklyRank)" : "Not ranked this week", systemImage: "chart.bar")
                    Spacer()
                    NavigationLink(value: HomeRoute.levelsInfo) {
                        Text("Levels & XP")
                            .font(MAFont.caption.weight(.medium))
                            .foregroundStyle(Color.ma.textLink)
                    }
                }
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
            }
        }
    }

    // The next tournament players can still join.
    private static func findNextEvent() async -> Tournament? {
        await FirestoreTournamentService().tournaments().first {
            ($0.status == .registrationOpen || $0.status == .scheduled) && $0.startAt > .now
        }
    }

    private func nextEventCard(_ event: Tournament) -> some View {
        CardView(fill: Color.ma.bgSelected) {
            HStack(spacing: MASpacing.md) {
                Image(systemName: "calendar")
                    .font(.title3)
                    .foregroundStyle(Color.ma.highlight)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Next event")
                        .font(MAFont.contextLabel)
                        .foregroundStyle(Color.ma.textMuted)
                    Text("\(event.name) · \(event.categoryName) · \(event.scheduleText)")
                        .font(MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textPrimary)
                }
                Spacer()
            }
        }
    }

    // Small helper for a titled section with an optional link on the right.
    @ViewBuilder
    private func section<Content: View>(_ title: String,
                                        trailing: (String, HomeRoute)? = nil,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            HStack {
                Text(title)
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textPrimary)
                Spacer()
                if let trailing {
                    NavigationLink(value: trailing.1) {
                        Text(trailing.0)
                            .font(MAFont.caption.weight(.medium))
                            .foregroundStyle(Color.ma.textLink)
                    }
                }
            }
            content()
        }
    }

    @ViewBuilder
    private func destination(for route: HomeRoute) -> some View {
        switch route {
        case .category(let category):
            CategoryQuizzesView(category: category)
        case .levelsInfo:
            LevelsInfoView()
        case .miniGame(let kind, let difficulty):
            switch kind {
            case .memory: MemoryGameView(difficulty: difficulty)
            case .language: LanguageGameView(difficulty: difficulty)
            case .creativity: CreativityGameView(difficulty: difficulty)
            }
        case .quiz(let quiz, let difficulty):
            QuizPracticeView(quiz: quiz, difficulty: difficulty)
        }
    }
}

// One square tile in the categories grid.
struct CategoryTile: View {
    let category: Category

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.sm) {
            Image(systemName: category.icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color.ma.textOnPrimary)
                .frame(width: MASize.iconTile, height: MASize.iconTile)
                .background(category.color)
                .clipShape(RoundedRectangle(cornerRadius: MARadius.tile, style: .continuous))
            Text(category.name)
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textPrimary)
            Text(category.detail)
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(MASpacing.md)
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
        .background(Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.lg, style: .continuous)
                .stroke(Color.ma.borderInk, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(category.name). \(category.detail)")
    }
}

#Preview {
    NavigationStack {
        PlayerHomeView()
            .environment({
                let store = SessionStore()
                store.debugSignIn(as: SeedData.player)
                return store
            }())
    }
}
