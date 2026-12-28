//
//  BracketView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// The bracket on its own page, for the host and for people who only watch.
struct BracketView: View {
    let isHost: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var model: TournamentLiveModel

    init(tournament: Tournament, isHost: Bool, uid: String? = nil) {
        self.isHost = isHost
        _model = State(initialValue: TournamentLiveModel(tournament: tournament, uid: uid, isPlayer: false))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.xl) {
                ScreenHeader(contextLabel: "\(isHost ? "Challenge Host" : "Player") · \(model.tournament.name)",
                             title: "Tournament bracket",
                             subtitle: "Single elimination · updates by itself")
                    .padding(.horizontal, MASpacing.page)
                TournamentStatusCard(model: model)
                    .padding(.horizontal, MASpacing.page)
                LiveBracket(model: model)
                SecondaryButton(isHost ? "Back to event management" : "Back", icon: "chevron.left") { dismiss() }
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
        .task { await model.listen() }
        .task { await model.tick() }
    }
}

// Who plays who, one column per round, with every answer as it happens.
struct LiveBracket: View {
    let model: TournamentLiveModel

    private var rounds: [Int] { Array(Set(model.state.matches.map(\.round))).sorted() }

    // The round to show first.
    private var currentRound: Int {
        switch model.state.phase {
        case .playing(let round), .rest(let round): round
        case .finished: model.state.totalRounds
        case .upcoming, .notEnoughPlayers: 1
        }
    }

    var body: some View {
        if !model.isLoaded {
            ProgressView("Loading bracket…")
                .frame(maxWidth: .infinity)
        } else if rounds.isEmpty {
            EmptyStateView(icon: "square.grid.3x3", title: "No bracket yet",
                           message: "It appears when at least 2 players have registered.")
                .padding(.horizontal, MASpacing.page)
        } else {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                legend.padding(.horizontal, MASpacing.page)
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        HStack(alignment: .top, spacing: MASpacing.lg) {
                            ForEach(rounds, id: \.self) { round in
                                column(round).id(round)
                            }
                        }
                    }
                    .contentMargins(.horizontal, MASpacing.page, for: .scrollContent)
                    .onAppear { proxy.scrollTo(currentRound, anchor: .leading) }
                    .onChange(of: currentRound) { _, round in
                        withAnimation { proxy.scrollTo(round, anchor: .leading) }
                    }
                }
            }
        }
    }

    private func column(_ round: Int) -> some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            Text(BracketBuilder.roundName(round, of: model.state.totalRounds))
                .font(MAFont.contextLabel)
                .textCase(.uppercase)
                .foregroundStyle(round == currentRound ? Color.ma.textLink : Color.ma.textMuted)
            ForEach(model.state.matches.filter { $0.round == round }) { match in
                BracketMatchCard(match: match, model: model)
            }
        }
        .frame(width: 270, alignment: .leading)
    }

    // The dots also have a tick or a cross, so they don't rely on colour.
    private var legend: some View {
        HStack(spacing: MASpacing.lg) {
            HStack(spacing: MASpacing.xs) { AnswerDot(isCorrect: true); Text("Right") }
            HStack(spacing: MASpacing.xs) { AnswerDot(isCorrect: false); Text("Wrong") }
        }
        .font(MAFont.caption)
        .foregroundStyle(Color.ma.textMuted)
        .accessibilityHidden(true)
    }
}

// One match in the bracket. Undecided slots show a lock.
private struct BracketMatchCard: View {
    let match: BracketMatch
    let model: TournamentLiveModel

    private var isMine: Bool {
        guard let uid = model.uid else { return false }
        return match.playerAId == uid || match.playerBId == uid
    }

    private var isPlaying: Bool {
        model.state.phase == .playing(round: match.round) && match.isReady && !match.isDecided
    }

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.sm) {
            if match.playerA == nil && match.playerB == nil {
                Label("Winners meet here", systemImage: "lock.fill")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            } else {
                Label(statusText, systemImage: isPlaying ? "dot.radiowaves.left.and.right" : "flag")
                    .font(MAFont.contextLabel)
                    .foregroundStyle(isPlaying ? Color.ma.textCorrect : Color.ma.textMuted)
                player(match.playerA, id: match.playerAId, side: .a)
                Divider().overlay(Color.ma.borderSoft)
                player(match.playerB, id: match.playerBId, side: .b)
            }
        }
        .padding(MASpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(isMine ? Color.ma.primary : Color.ma.borderInk, lineWidth: isMine ? 2 : 1)
        )
    }

    private var statusText: String {
        if match.isBye { return "Bye" }
        if match.isDecided { return "Finished" }
        guard isPlaying else { return "Up next" }
        let done = [match.playerAId, match.playerBId].compactMap { model.play(of: $0, in: match.round)?.results.count }
        let total = model.tournament.questionsPerRound
        return "Live · question \(min((done.max() ?? 0) + 1, total)) of \(total)"
    }

    private func player(_ name: String?, id: String?, side: MatchSide) -> some View {
        let play = model.play(of: id, in: match.round)
        let hasWon = match.winningSide == side
        let hasLost = match.isDecided && !hasWon
        return VStack(alignment: .leading, spacing: MASpacing.xs) {
            HStack(spacing: MASpacing.sm) {
                AvatarInitials(name: name ?? "?", size: 30, tint: hasLost || name == nil ? Color.ma.bgDisabled : Color.ma.primary)
                Text(displayName(name, id: id))
                    .font(hasWon ? MAFont.rowTitle.weight(.bold) : MAFont.rowTitle)
                    .foregroundStyle(hasLost ? Color.ma.textMuted : Color.ma.textPrimary)
                    .strikethrough(hasLost)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if hasWon {
                    Label("Won", systemImage: "crown.fill")
                        .font(MAFont.caption.weight(.bold))
                        .foregroundStyle(Color.ma.textOnPrimary)
                        .padding(.horizontal, MASpacing.sm)
                        .padding(.vertical, 2)
                        .background(Color.ma.accent, in: Capsule())
                } else if hasLost {
                    Text("Out")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                } else if let play {
                    Text(play.points.formatted())
                        .font(MAFont.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color.ma.textPrimary)
                }
            }
            if let play, !play.results.isEmpty {
                AnswerDots(results: play.results)
                    .opacity(hasLost ? 0.5 : 1)
            }
        }
        .padding(MASpacing.sm)
        .background(hasWon ? Color.ma.bgSelected : Color.clear,
                    in: RoundedRectangle(cornerRadius: MARadius.sm, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(displayName(name, id: id))
        .accessibilityValue([hasWon ? "Won" : hasLost ? "Out" : "",
                             play.map { "\($0.correct) right of \($0.results.count) answered" } ?? ""]
            .filter { !$0.isEmpty }.joined(separator: ", "))
    }

    private func displayName(_ name: String?, id: String?) -> String {
        guard let name else { return "To be decided" }
        return id != nil && id == model.uid ? "\(name) (you)" : name
    }
}

// Green with a tick for a right answer, red with a cross for a wrong one.
struct AnswerDot: View {
    let isCorrect: Bool

    var body: some View {
        Image(systemName: isCorrect ? "checkmark" : "xmark")
            .font(.system(size: 8, weight: .black))
            .foregroundStyle(Color.ma.textOnPrimary)
            .frame(width: 16, height: 16)
            .background(isCorrect ? Color.ma.correct : Color.ma.wrong, in: Circle())
    }
}

struct AnswerDots: View {
    let results: [Bool]

    var body: some View {
        FlowLayout(spacing: 4) {
            ForEach(results.indices, id: \.self) { AnswerDot(isCorrect: results[$0]) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(results.filter { $0 }.count) right, \(results.filter { !$0 }.count) wrong")
    }
}

#Preview("Bracket · dark") {
    NavigationStack {
        BracketView(tournament: SeedData.tournaments[0], isHost: false, uid: "alex")
    }
    .preferredColorScheme(.dark)
}

#Preview("Bracket · light") {
    NavigationStack {
        BracketView(tournament: SeedData.tournaments[0], isHost: true)
    }
    .preferredColorScheme(.light)
}
