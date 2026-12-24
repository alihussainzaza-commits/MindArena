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
    private(set) var checkedIn: Set<String> = []
    // The match currently being opened or finished, to disable its buttons.
    private(set) var workingOn: String?
    var errorMessage: String?

    private let service: TournamentServiceProtocol

    init(tournament: Tournament, service: TournamentServiceProtocol? = nil) {
        self.tournament = tournament
        self.service = service ?? FirestoreTournamentService()
    }

    var hasStarted: Bool { tournament.status == .live || tournament.status == .completed }
    var isOver: Bool { BracketBuilder.isOver(matches) }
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
        let latest = await service.refresh(tournament)
        let bracket = await service.bracket(for: latest)
        let places = await service.registrations(for: latest)
        // A button was tapped while this was loading, so these could be old.
        guard workingOn == nil else { return }
        tournament = latest
        matches = bracket
        checkedIn = Set(places.filter(\.checkedIn).map(\.id))
        isLoading = false
    }

    // Keeps the check-ins up to date while the host is looking at this screen.
    func keepUpdating() async {
        while !Task.isCancelled {
            await load()
            if isOver { return }
            try? await Task.sleep(for: .seconds(5))
        }
    }

    // Names of the players in this match who haven't checked in yet.
    func missingPlayers(in match: BracketMatch) -> [String] {
        var missing: [String] = []
        if let id = match.playerAId, !checkedIn.contains(id) { missing.append(match.playerA ?? "Player") }
        if let id = match.playerBId, !checkedIn.contains(id) { missing.append(match.playerB ?? "Player") }
        return missing
    }

    func giveNoShow(_ match: BracketMatch) async {
        workingOn = match.id
        matches = await service.giveNoShow(match, in: tournament)
        workingOn = nil
        if matches.first(where: { $0.id == match.id })?.isDecided != true {
            errorMessage = "The no-show wasn't saved. The player may have just checked in."
        }
        await load()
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
        if isOver { tournament.status = .completed }
        if matches.first(where: { $0.id == match.id })?.isDecided != true {
            errorMessage = "This match hasn't been played yet. Open the lobby to start it."
        }
    }
}

struct HostRoundsView: View {
    @Environment(HostRouter.self) private var router
    @State private var model: HostRoundsViewModel
    @State private var noShowMatch: BracketMatch?

    init(tournament: Tournament) {
        _model = State(initialValue: HostRoundsViewModel(tournament: tournament))
    }

    var body: some View {
        RoomScreen(navigationTitle: "Run rounds", isWide: true) {
            ScreenHeader(contextLabel: "Challenge Host · \(model.tournament.name)",
                         title: title,
                         subtitle: "\(model.tournament.questionsPerRound) questions per match · winners advance, ties go to the faster player.")

            if model.isLoading {
                ProgressView().frame(maxWidth: .infinity)
            } else if let champion = model.champion {
                championCard(champion)
            } else if model.isOver {
                EmptyStateView(icon: "person.slash", title: "No champion",
                               message: "Nobody checked in for the final, so there is no winner.")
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
            if isOnTop { await model.keepUpdating() }
        }
        .refreshable { await model.load() }
        .confirmationDialog("Give a no-show loss?", isPresented: Binding(
            get: { noShowMatch != nil },
            set: { if !$0 { noShowMatch = nil } }
        ), titleVisibility: .visible, presenting: noShowMatch) { match in
            Button("Give no-show loss", role: .destructive) {
                Task { await model.giveNoShow(match) }
            }
        } message: { match in
            Text(noShowMessage(for: match))
        }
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
        if model.isOver { return "Tournament complete" }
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
            CardGrid {
                ForEach(model.currentMatches) { match in
                    matchCard(match)
                }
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
                        .foregroundStyle(Color.ma.textCorrect)
                } else if match.roomCode == nil && !model.missingPlayers(in: match).isEmpty {
                    Label("Waiting for \(model.missingPlayers(in: match).formatted()) to check in", systemImage: "clock")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    SecondaryButton(model.workingOn == match.id ? "Saving…" : "Give no-show loss", icon: "person.slash") {
                        noShowMatch = match
                    }
                    .disabled(model.workingOn != nil)
                } else if let code = match.roomCode {
                    Text("Room code \(code) · players join from their tournament page.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    AdaptiveStack(spacing: MASpacing.sm) {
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

    private func noShowMessage(for match: BracketMatch) -> String {
        let missing = model.missingPlayers(in: match)
        if missing.count > 1 { return "\(missing.formatted()) are both out of the tournament." }
        let opponent = missing.first == match.playerA ? match.playerB : match.playerA
        return "\(missing.first ?? "The player") is out and \(opponent ?? "the opponent") advances."
    }

    private func championCard(_ champion: String) -> some View {
        CardView(fill: Color.ma.bgSelected) {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Label("Champion: \(champion)", systemImage: "crown.fill")
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.highlight)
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
