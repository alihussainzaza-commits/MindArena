//
//  BracketView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Loads the bracket and groups the matches by round.
@MainActor
@Observable
final class BracketViewModel {
    let tournament: Tournament
    private(set) var matches: [BracketMatch] = []
    private(set) var isLoading = true

    private let service: TournamentServiceProtocol

    init(tournament: Tournament, service: TournamentServiceProtocol? = nil) {
        self.tournament = tournament
        self.service = service ?? FirestoreTournamentService()
    }

    var roundNumbers: [Int] {
        Array(Set(matches.map(\.round))).sorted()
    }

    // Counted from the real bracket, it's smaller when fewer players register.
    var totalRounds: Int { roundNumbers.last ?? tournament.rounds }

    func matches(in round: Int) -> [BracketMatch] {
        matches.filter { $0.round == round }
    }

    func load() async {
        matches = await service.bracket(for: tournament)
        isLoading = false
    }
}

// Single-elimination bracket, scrolling sideways one round per column.
// Players see their own branch highlighted; hosts see the whole bracket.
struct BracketView: View {
    let isHost: Bool
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var model: BracketViewModel

    init(tournament: Tournament, isHost: Bool) {
        self.isHost = isHost
        _model = State(initialValue: BracketViewModel(tournament: tournament))
    }

    private var myName: String { session.currentUser?.displayName ?? SeedData.player.displayName }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.xl) {
                ScreenHeader(contextLabel: "\(isHost ? "Challenge Host" : "Player") · \(model.tournament.name)",
                             title: isHost ? "Tournament bracket" : "Your path to the title",
                             subtitle: isHost ? "Single elimination" : "Single elimination · Your branch is highlighted below.")
                    .padding(.horizontal, MASpacing.page)

                if model.isLoading {
                    ProgressView("Loading bracket…")
                        .frame(maxWidth: .infinity)
                } else if model.matches.isEmpty {
                    EmptyStateView(icon: "square.grid.3x3", title: "No bracket yet",
                                   message: "It appears when at least 2 players have registered.")
                        .padding(.horizontal, MASpacing.page)
                }

                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: MASpacing.lg) {
                        ForEach(model.roundNumbers, id: \.self) { round in
                            VStack(alignment: .leading, spacing: MASpacing.md) {
                                Text(BracketBuilder.roundName(round, of: model.totalRounds))
                                    .font(MAFont.contextLabel)
                                    .textCase(.uppercase)
                                    .foregroundStyle(Color.ma.textMuted)
                                ForEach(model.matches(in: round)) { match in
                                    BracketMatchCard(match: match,
                                                     highlight: !isHost && match.involves(myName),
                                                     myName: isHost ? nil : myName)
                                }
                            }
                            .frame(width: 200, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, MASpacing.page)
                }

                VStack(spacing: MASpacing.sm) {
                    InfoNote(text: "Winners advance after each completed round. Byes fill incomplete brackets.", icon: "arrow.right.circle")
                    if !isHost && model.tournament.isRegistered {
                        NavigationLink(value: TournamentRoute.matchLobby(model.tournament)) {
                            ButtonLabel(title: "Join your next match", icon: "play.fill")
                        }
                        .buttonStyle(.plain)
                    }
                    SecondaryButton(isHost ? "Back to event management" : "Back to event details",
                                    icon: "chevron.left") { dismiss() }
                }
                .padding(.horizontal, MASpacing.page)
            }
            .padding(.vertical, MASpacing.lg)
            // The rounds scroll sideways, so iPad can show more of them at once.
            .frame(maxWidth: 1040)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Bracket")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load() }
        .refreshable { await model.load() }
    }
}

// One match in the bracket. Undecided slots show a lock.
private struct BracketMatchCard: View {
    let match: BracketMatch
    let highlight: Bool
    let myName: String?

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.xs) {
            if match.playerA == nil && match.playerB == nil {
                Label("Winners meet here", systemImage: "lock.fill")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            } else {
                slot(match.playerA)
                Divider().overlay(Color.ma.borderSoft)
                slot(match.playerB)
            }
        }
        .padding(MASpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(highlight ? Color.ma.bgSelected : Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(highlight ? Color.ma.primary : Color.ma.borderInk, lineWidth: highlight ? 2 : 1)
        )
        .accessibilityElement(children: .combine)
    }

    private func slot(_ name: String?) -> some View {
        let isWinner = name != nil && name == match.winner
        return HStack(spacing: MASpacing.xs) {
            Text(displayName(name))
                .font(isWinner ? MAFont.rowTitle.weight(.semibold) : MAFont.rowTitle)
                .foregroundStyle(name == "Bye" ? Color.ma.textMuted : Color.ma.textPrimary)
                .lineLimit(1)
            Spacer()
            if isWinner {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.ma.correct)
                    .accessibilityLabel("Winner")
            }
        }
    }

    private func displayName(_ name: String?) -> String {
        guard let name else { return "TBD" }
        return name == myName ? "\(name) (you)" : name
    }
}

#Preview("Bracket · dark") {
    NavigationStack {
        BracketView(tournament: SeedData.tournaments[0], isHost: false)
    }
    .environment(SessionStore())
    .preferredColorScheme(.dark)
}
