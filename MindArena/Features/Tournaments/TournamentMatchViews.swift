//
//  TournamentMatchViews.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// The two players about to meet in a tournament round.
struct TournamentMatchLobbyView: View {
    let tournament: Tournament
    @State private var showRound = false
    // Live version: the player's own match and its room.
    @State private var match: BracketMatch?
    @State private var matchRoom: GameRoom?
    // Rounds in the real bracket, which is smaller when fewer players register.
    @State private var totalRounds: Int?
    @State private var isLoading = true
    @State private var errorText: String?

    private let me = RoomPlayer(id: "alex", nickname: "Alex Morgan", level: 7, isReady: true)
    private let opponent = RoomPlayer(id: "jo", nickname: "Jo Chen", level: 6, isReady: true)

    private var roundName: String { BracketBuilder.roundName(2, of: tournament.rounds) }
    private var isLive: Bool { FirestoreRoomService().syncsLive }

    var body: some View {
        Group {
            if isLive {
                liveLobby
            } else {
                sampleLobby
            }
        }
        .navigationDestination(item: $matchRoom) { room in
            RoomLobbyView(room: room)
        }
    }

    // With Firestore: shows the player's match once the host opens its room.
    private var liveLobby: some View {
        RoomScreen(navigationTitle: "Match lobby") {
            ScreenHeader(contextLabel: "Player · \(tournament.name)",
                         title: match.map { "\($0.playerA ?? "") vs. \($0.playerB ?? "")" } ?? "Your next match",
                         subtitle: "\(tournament.questionsPerRound) questions · \(tournament.timerSeconds) sec each")
            if isLoading {
                ProgressView().frame(maxWidth: .infinity)
            } else if let match {
                InfoNote(text: "\(BracketBuilder.roundName(match.round, of: totalRounds ?? tournament.rounds)) · room \(match.roomCode ?? ""). Tap ready in the room; the host starts the match.",
                         icon: "person.2")
                PrimaryButton("Join match room", icon: "play.fill") {
                    Task { await joinRoom(code: match.roomCode) }
                }
            } else {
                EmptyStateView(icon: "hourglass", title: "No match room yet",
                               message: "The host opens your room when your match is ready. Pull to refresh.")
            }
            if let errorText {
                Text(errorText)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textError)
            }
            NavigationLink(value: TournamentRoute.bracket(tournament)) {
                ButtonLabel(title: "View bracket", icon: "square.grid.3x3", style: .secondary)
            }
            .buttonStyle(.plain)
        }
        .task { await loadMatch() }
        .refreshable { await loadMatch() }
    }

    private func loadMatch() async {
        let service = FirestoreTournamentService()
        totalRounds = await service.bracket(for: tournament).map(\.round).max()
        match = await service.myMatch(in: tournament)
        isLoading = false
    }

    private func joinRoom(code: String?) async {
        guard let code else { return }
        do {
            matchRoom = try await FirestoreRoomService().room(withCode: code)
            errorText = nil
        } catch let error as RoomJoinError {
            errorText = "\(error.errorDescription ?? "") \(error.advice)"
        } catch {
            errorText = "We couldn't open the match room. Try again."
        }
    }

    // Sample data: the fixed lobby from the prototype.
    private var sampleLobby: some View {
        RoomScreen(navigationTitle: "Match lobby") {
            ScreenHeader(contextLabel: "Player · \(tournament.name) · \(roundName)",
                         title: "Alex vs. Jo",
                         subtitle: "\(tournament.questionsPerRound) questions · \(tournament.timerSeconds) sec each")

            VStack(spacing: MASpacing.sm) {
                LobbyPlayerRow(player: me, isCurrentUser: true)
                LobbyPlayerRow(player: opponent)
            }

            InfoNote(text: "If disconnected, reconnect within 45 seconds. If you do not return, the opponent advances and your earned points are kept.",
                     icon: "wifi.exclamationmark")

            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Start round", icon: "play.fill") { showRound = true }
                NavigationLink(value: TournamentRoute.bracket(tournament)) {
                    ButtonLabel(title: "View bracket", icon: "square.grid.3x3", style: .secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .fullScreenCover(isPresented: $showRound) {
            TournamentRoundFlowView(tournament: tournament)
        }
    }
}

// The round shown full screen: questions → round result → answer review or bracket.
struct TournamentRoundFlowView: View {
    let tournament: Tournament
    @Environment(\.dismiss) private var dismiss
    @State private var review: MatchResultsViewModel

    init(tournament: Tournament) {
        self.tournament = tournament
        _review = State(initialValue: MatchResultsViewModel(room: Self.roundRoom(for: tournament)))
    }

    // A tournament round plays like a two-player room.
    static func roundRoom(for tournament: Tournament) -> GameRoom {
        GameRoom(id: "\(tournament.id)-round", code: "", name: tournament.name,
                 hostName: tournament.hostName, quizTitle: tournament.quizTitle,
                 category: tournament.category, questionCount: tournament.questionsPerRound,
                 timerSeconds: tournament.timerSeconds, maxPlayers: 2)
    }

    var body: some View {
        NavigationStack {
            LiveMatchView(room: Self.roundRoom(for: tournament))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Leave round") { dismiss() }
                    }
                }
                .navigationDestination(for: MatchRoute.self) { route in
                    switch route {
                    case .results:
                        TournamentRoundResultView(tournament: tournament) { dismiss() }
                    case .answerReview:
                        AnswerReviewView(model: review)
                    }
                }
                .tournamentDestinations()
        }
        .task { await review.load() }
    }
}

struct TournamentRoundResultView: View {
    let tournament: Tournament
    let onDone: () -> Void

    private var nextRound: String { BracketBuilder.roundName(3, of: tournament.rounds).lowercased() }

    var body: some View {
        RoomScreen(navigationTitle: "Round result") {
            ScreenHeader(contextLabel: "Player · \(tournament.name)",
                         title: "You're through!",
                         subtitle: "You advance to the \(nextRound).")

            HStack(spacing: MASpacing.md) {
                MetricTile(value: "1,240", label: "Alex (you)", icon: "crown")
                MetricTile(value: "1,090", label: "Jo Chen", icon: "person")
            }

            CardView(fill: Color.ma.bgSelected) {
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Text("Next: Alex vs. Sam")
                        .font(MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textPrimary)
                    Text("Your next lobby opens before the match.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            .accessibilityElement(children: .combine)

            InfoNote(text: "The champion receives their badge and +\(tournament.rewardXP) XP after the final. Check Progress for delivered rewards.",
                     icon: "medal")

            VStack(spacing: MASpacing.sm) {
                NavigationLink(value: TournamentRoute.bracket(tournament)) {
                    ButtonLabel(title: "View updated bracket", icon: "square.grid.3x3")
                }
                .buttonStyle(.plain)
                NavigationLink(value: MatchRoute.answerReview) {
                    ButtonLabel(title: "Review round answers", icon: "list.bullet.clipboard", style: .secondary)
                }
                .buttonStyle(.plain)
                TextLink("Done", action: onDone)
                    .frame(maxWidth: .infinity, minHeight: MASize.hitTarget)
            }
        }
        .navigationBarBackButtonHidden()
    }
}

#Preview("Match lobby · dark") {
    NavigationStack {
        TournamentMatchLobbyView(tournament: SeedData.tournaments[0]).tournamentDestinations()
    }
    .environment(SessionStore())
    .preferredColorScheme(.dark)
}

#Preview("Round result · light") {
    NavigationStack {
        TournamentRoundResultView(tournament: SeedData.tournaments[0]) {}
    }
    .preferredColorScheme(.light)
}
