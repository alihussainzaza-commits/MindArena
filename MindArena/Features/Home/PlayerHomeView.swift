//
//  PlayerHomeView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Screens the player home can push to.
enum HomeRoute: Hashable {
    case mode(GameMode)
    case category(Category)
    case levelsInfo
    case miniGame(MiniGameKind, Difficulty)
    case quiz(QuizSummary, Difficulty)
}

// The three game modes on the home screen.
enum GameMode: String, Identifiable {
    case multiplayer, atlas, tournaments

    var id: String { rawValue }

    var title: String {
        switch self {
        case .multiplayer: "Multiplayer"
        case .atlas: "Bot opponent"
        case .tournaments: "Tournaments"
        }
    }

    var kind: CharacterKind {
        switch self {
        case .multiplayer: .players
        case .atlas: .atlas
        case .tournaments: .trophy
        }
    }
}

// The player's main screen: their level, the game modes, the categories
// and the next event.
struct PlayerHomeView: View {
    @Environment(SessionStore.self) private var session
    @ReducedMotion private var reduceMotion
    @Namespace private var cards
    @State private var path = NavigationPath()
    // The card that is opening or whose page is open.
    @State private var openCard: String?
    // Loading that starts on the tap, before the page is there.
    @State private var rooms: RoomBrowserViewModel?
    @State private var tournaments: TournamentListViewModel?
    @State private var quizzes: Task<[QuizSummary], Never>?
    @State private var nextEvent: Tournament?
    @State private var model = CatalogViewModel()
    @Environment(AtlasDirector.self) private var atlas: AtlasDirector?

    private var user: AppUser { session.currentUser ?? SeedData.player }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: MASpacing.xl) {
                    LevelHeader(user: user)

                    LevelUpCard()

                    section("Game modes") {
                        VStack(spacing: MASpacing.md) {
                            modeCard(.multiplayer, isMain: true)
                            CardRows(items: [GameMode.atlas, .tournaments]) { mode, isWide in
                                modeCard(mode, isWide: isWide)
                            }
                        }
                    }

                    section("Practice") {
                        CardRows(items: model.categories) { category, isWide in
                            CharacterCard(title: category.name, line: category.token.shortLine, button: "Play",
                                          kind: CharacterKind(category: category.token), isWide: isWide, isOpen: openCard == category.id) {
                                open(category.id, .category(category))
                            }
                            .matchedTransitionSource(id: category.id, in: cards)
                        }
                    }

                    if let nextEvent {
                        NavigationLink(value: nextEvent.isRegistered ? TournamentRoute.details(nextEvent) : .registration(nextEvent)) {
                            nextEventCard(nextEvent)
                        }
                        .buttonStyle(.pressable)
                    }
                }
                .padding(.horizontal, MASpacing.page)
                .padding(.bottom, MASpacing.xl)
                .frame(maxWidth: MASpacing.readableWidth)
                .frame(maxWidth: .infinity)
            }
            // Every touch and scroll tells Atlas that someone is there.
            .simultaneousGesture(TapGesture().onEnded { atlas?.touched() })
            .onScrollPhaseChange { _, phase in
                if phase != .idle { atlas?.touched() }
            }
            .maScreenBackground()
            .screenTitle("Play", darkHeader: true)
            .navigationDestination(for: HomeRoute.self) { destination(for: $0) }
            // Back on this page, also after a swipe. A cancelled swipe doesn't change the path.
            .onChange(of: path.isEmpty) { _, isHome in
                if isHome { openCard = nil }
            }
            .roomDestinations()
            .tournamentDestinations()
            .botDestinations()
            .task { await model.loadCategories() }
            .task { await session.refreshWeeklyRank() }
            .task { nextEvent = await Self.findNextEvent() }
        }
    }

    // MARK: Pieces of the screen

    private func modeCard(_ mode: GameMode, isMain: Bool = false, isWide: Bool = false) -> some View {
        CharacterCard(title: mode.title, button: mode == .tournaments ? "View" : "Play", kind: mode.kind,
                      isWide: isWide, isMain: isMain, isOpen: openCard == mode.id) {
            open(mode.id, .mode(mode))
        }
        .matchedTransitionSource(id: mode.id, in: cards)
    }

    // The colour grows for a moment and then the page zooms out of the card.
    private func open(_ card: String, _ route: HomeRoute) {
        // A second tap does nothing while the first one is opening.
        guard openCard == nil, path.isEmpty else { return }
        openCard = card
        startLoading(route)
        guard !reduceMotion else {
            path.append(route)
            return
        }
        Task {
            try? await Task.sleep(for: .seconds(0.22))
            guard openCard == card, path.isEmpty else { return }
            path.append(route)
        }
    }

    private func startLoading(_ route: HomeRoute) {
        switch route {
        case .mode(.multiplayer):
            rooms = RoomBrowserViewModel()
            rooms?.loadEarly()
        case .mode(.tournaments):
            tournaments = TournamentListViewModel()
            tournaments?.loadEarly()
        case .category(let category):
            quizzes = Task { await model.quizzes(for: category.token) }
        default:
            break
        }
    }

    // The next tournament players can still join.
    private static func findNextEvent() async -> Tournament? {
        await FirestoreTournamentService().tournaments().first {
            ($0.status == .registrationOpen || $0.status == .scheduled) && $0.startAt > .now
        }
    }

    private func nextEventCard(_ event: Tournament) -> some View {
        CardView {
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

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            RoomSectionHeader(title: title)
            content()
        }
    }

    @ViewBuilder
    private func destination(for route: HomeRoute) -> some View {
        switch route {
        case .mode(let mode):
            Group {
                switch mode {
                case .multiplayer: RoomBrowserView(model: rooms)
                case .atlas: BotSetupView()
                case .tournaments: TournamentListingView(model: tournaments)
                }
            }
            .opensFromCard(id: mode.id, in: cards)
        case .category(let category):
            CategoryQuizzesView(category: category, early: quizzes)
                .opensFromCard(id: category.id, in: cards)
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

#Preview {
    PlayerHomeView()
        .environment({
            let store = SessionStore()
            store.debugSignIn(as: SeedData.player)
            return store
        }())
}
