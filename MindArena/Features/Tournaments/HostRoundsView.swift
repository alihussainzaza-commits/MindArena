//
//  HostRoundsView.swift
//  MindArena
//
//  Created by Ali Hussain on 15/12/2026.
//

import SwiftUI

// The host runs the tournament from here: start it, open a room for each
// match, and finish the match once the two players are done.
@MainActor
@Observable
final class HostRoundsViewModel {
    private(set) var tournament: Tournament
    private(set) var matches: [BracketMatch] = []
    private(set) var isLoading = true
    // The match currently being opened or finished, to disable its buttons.
    private(set) var workingOn: String?
    var errorMessage: String?

    private let service: TournamentServiceProtocol

    init(tournament: Tournament, service: TournamentServiceProtocol? = nil) {
        self.tournament = tournament
        self.service = service ?? FirestoreTournamentService()
    }

    var hasStarted: Bool { tournament.status == .live || tournament.status == .completed }
    var champion: String? { BracketBuilder.champion(matches) }
    var totalRounds: Int { matches.map(\.round).max() ?? tournament.rounds }

    // The lowest round that still has matches to play.
    var currentRound: Int? {
        BracketBuilder.playable(matches).map(\.round).min()
    }

    var currentMatches: [BracketMatch] {
        guard let currentRound else { return [] }
        return matches.filter { $0.round == currentRound && !$0.isBye }
    }

    // The event passed in can be old, so its status is loaded again. Otherwise
    // a running tournament could show "Start" and lose its bracket.
    func load() async {
        if let latest = await service.hostedTournaments().first(where: { $0.id == tournament.id }) {
            tournament = latest
        }
        matches = await service.bracket(for: tournament)
        isLoading = false
    }

    // Fewer than 2 players means the event can't run, the host should cancel instead.
    func start() async {
        workingOn = "start"
        let started = await service.start(tournament)
        workingOn = nil
        guard !started.isEmpty else {
            errorMessage = "At least 2 players must register before the tournament can start."
            return
        }
        matches = started
        tournament.status = .live
    }

    func openRoom(for match: BracketMatch) async -> GameRoom? {
        workingOn = match.id
        defer { workingOn = nil }
        do {
            let room = try await service.openRoom(for: match, in: tournament)
            if let index = matches.firstIndex(where: { $0.id == match.id }) {
                matches[index].roomId = room.id
                matches[index].roomCode = room.code
            }
            return room
        } catch {
            errorMessage = "The match room couldn't be opened. Check your connection and try again."
            return nil
        }
    }

    // A room that is already open is loaded again instead of making a new one.
    func openRoomIfNeeded(_ match: BracketMatch) async -> GameRoom? {
        guard let roomId = match.roomId else { return await openRoom(for: match) }
        return await FirestoreRoomService().room(withID: roomId)
    }

    func finish(_ match: BracketMatch) async {
        workingOn = match.id
        matches = await service.finish(match, in: tournament)
        workingOn = nil
        if champion != nil { tournament.status = .completed }
    }
}

struct HostRoundsView: View {
    @Environment(HostRouter.self) private var router
    @State private var model: HostRoundsViewModel

    init(tournament: Tournament) {
        _model = State(initialValue: HostRoundsViewModel(tournament: tournament))
    }

    var body: some View {
        RoomScreen(navigationTitle: "Run rounds") {
            ScreenHeader(contextLabel: "Challenge Host · \(model.tournament.name)",
                         title: title,
                         subtitle: "\(model.tournament.questionsPerRound) questions per match · winners advance, ties go to the faster player.")

            if model.isLoading {
                ProgressView().frame(maxWidth: .infinity)
            } else if let champion = model.champion {
                championCard(champion)
            } else if !model.hasStarted {
                notStarted
            } else {
                roundMatches
            }

            NavigationLink(value: HostRoute.bracket(model.tournament)) {
                ButtonLabel(title: "View full bracket", icon: "square.grid.3x3", style: .secondary)
            }
            .buttonStyle(.plain)
        }
        // Loads again each time the host comes back from a match.
        .task(id: isOnTop) {
            if isOnTop { await model.load() }
        }
        .refreshable { await model.load() }
        .alert("Tournament", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK") {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    // False while a lobby, match or bracket is open above this screen.
    private var isOnTop: Bool {
        if case .rounds? = router.path.last { return true }
        return router.path.isEmpty
    }

    private var title: String {
        if model.champion != nil { return "Tournament complete" }
        guard model.hasStarted else { return "Ready to start" }
        guard let round = model.currentRound else { return "Rounds" }
        return BracketBuilder.roundName(round, of: model.totalRounds)
    }

    private var notStarted: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            InfoNote(text: "\(model.tournament.registrationText). Starting builds round 1 from the registrations; byes fill the empty places.",
                     icon: "person.3")
            PrimaryButton(model.workingOn == "start" ? "Starting…" : "Start tournament", icon: "play.fill",
                          isEnabled: model.workingOn == nil) {
                Task { await model.start() }
            }
        }
    }

    private var roundMatches: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            RoomSectionHeader(title: "Matches this round")
            ForEach(model.currentMatches) { match in
                matchCard(match)
            }
        }
    }

    private func matchCard(_ match: BracketMatch) -> some View {
        CardView(fill: Color.ma.bgSurface) {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Text("\(match.playerA ?? "TBD") vs \(match.playerB ?? "TBD")")
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                if let winner = match.winner {
                    Label("\(winner) advances", systemImage: "checkmark.circle.fill")
                        .font(MAFont.caption.weight(.semibold))
                        .foregroundStyle(Color.ma.correct)
                } else if let code = match.roomCode {
                    Text("Room code \(code) · players join from their tournament page.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    HStack(spacing: MASpacing.sm) {
                        SecondaryButton("Open lobby", icon: "person.2") {
                            Task {
                                if let room = await model.openRoomIfNeeded(match) { router.push(.lobby(room)) }
                            }
                        }
                        PrimaryButton(model.workingOn == match.id ? "Saving…" : "Finish match", icon: "flag.checkered",
                                      isEnabled: model.workingOn == nil) {
                            Task { await model.finish(match) }
                        }
                    }
                } else {
                    PrimaryButton(model.workingOn == match.id ? "Opening…" : "Open match room", icon: "plus",
                                  isEnabled: model.workingOn == nil) {
                        Task {
                            if let room = await model.openRoom(for: match) { router.push(.lobby(room)) }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func championCard(_ champion: String) -> some View {
        CardView(fill: Color.ma.bgSelected) {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Label("Champion: \(champion)", systemImage: "crown.fill")
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.accent)
                Text("\(model.tournament.rewardBadge) badge + \(model.tournament.rewardXP) bonus XP")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Rounds · dark") {
    NavigationStack {
        HostRoundsView(tournament: SeedData.tournaments[0])
    }
    .environment(HostRouter())
    .preferredColorScheme(.dark)
}

#Preview("Rounds · light") {
    NavigationStack {
        HostRoundsView(tournament: SeedData.tournaments[0])
    }
    .environment(HostRouter())
    .preferredColorScheme(.light)
}
