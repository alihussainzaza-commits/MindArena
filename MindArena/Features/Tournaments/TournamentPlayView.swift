//
//  TournamentPlayView.swift
//  MindArena
//
//  Created by Ali Hussain on 28/12/2026.
//

import SwiftUI

// The player's match. The next question comes by itself after each answer.
struct TournamentPlayView: View {
    let model: TournamentLiveModel
    @State private var isLeaving = false

    var body: some View {
        ScrollViewReader { proxy in
            RoomScreen(navigationTitle: model.tournament.name, spacing: MASpacing.lg) {
                if let question = model.question, let play = model.play {
                    header(play)
                    QuestionCard(question: question)
                    AnswerGrid(question: question,
                               state: { model.phase.state(of: $0, selected: model.selected, correct: question.correctIndex) },
                               onSelect: { model.select($0) })
                    VStack(alignment: .leading, spacing: MASpacing.lg) { feedback(question) }
                        .id(AnswerMoments.feedbackID)
                }
            }
            .modifier(AnswerMoments(phase: model.phase, selected: model.selected,
                                    correctIndex: model.question?.correctIndex, scroll: proxy))
        }
        .navigationBarBackButtonHidden()
        .hidesTabBar()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Give up") { isLeaving = true }
            }
        }
        .confirmationDialog("Give up this match?", isPresented: $isLeaving, titleVisibility: .visible) {
            Button("Give up", role: .destructive) { model.leaveMatch() }
        } message: {
            Text("You'll be out of the tournament.")
        }
    }

    @ViewBuilder
    private func header(_ play: TournamentPlay) -> some View {
        QuestionHeader(label: BracketBuilder.roundName(play.round, of: model.state.totalRounds), index: model.index,
                       count: model.questions.count, score: play.points, secondsLeft: model.timeLeft,
                       totalSeconds: play.timerSeconds, isStopped: model.phase != .choosing) {
            Text("\(opponentName): \((model.opponentPlay?.points ?? 0).formatted())")
                .font(MAFont.caption)
                .monospacedDigit()
                .foregroundStyle(Color.ma.textMuted)
        }
        .id(AnswerMoments.topID)

        if !play.results.isEmpty { AnswerDots(results: play.results) }
    }

    private var opponentName: String {
        model.snapshot.registrations.first { $0.id == model.play?.opponentId }?.name ?? "Opponent"
    }

    @ViewBuilder
    private func feedback(_ question: LiveQuestion) -> some View {
        switch model.phase {
        case .choosing:
            PrimaryButton("Submit", icon: "checkmark", isEnabled: model.selected != nil) { model.submit() }
        case .locked(let choice, let points):
            AnswerFeedbackCard(outcome: choice == question.correctIndex ? .correct(points: points) : .wrong,
                               question: question) { nextNote }
        case .timedOut:
            AnswerFeedbackCard(outcome: .timedOut(message: "No answer, 0 points."),
                               question: question) { nextNote }
        }
    }

    private var nextNote: some View {
        Text(model.play?.finishedAt == nil ? "Next question is coming." : "That was the last one.")
            .font(MAFont.caption)
            .foregroundStyle(Color.ma.textMuted)
    }
}

// What is happening now: the countdown, waiting for others, through, out, or the champion.
struct TournamentStatusCard: View {
    let model: TournamentLiveModel

    var body: some View {
        if model.isLoaded {
            CardView(fill: Color.ma.bgSelected) {
                HStack(alignment: .top, spacing: MASpacing.md) {
                    Image(systemName: content.icon)
                        .font(.title2)
                        .foregroundStyle(Color.ma.highlight)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: MASpacing.xs) {
                        Text(content.title)
                            .font(MAFont.section)
                            .monospacedDigit()
                            .foregroundStyle(Color.ma.textPrimary)
                        Text(content.detail)
                            .font(MAFont.caption)
                            .monospacedDigit()
                            .foregroundStyle(Color.ma.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if model.rewards.newXP > 0 {
                            Label("+\(model.rewards.newXP) XP", systemImage: "bolt.fill")
                                .font(MAFont.caption.weight(.bold))
                                .foregroundStyle(Color.ma.textCorrect)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)

            if !model.rewards.blockedRounds.isEmpty {
                InfoNote(text: "No XP. You two gave away too many wins today.",
                         icon: "hand.raised", tint: Color.ma.textWarning)
            }
        }
    }

    private typealias Content = (icon: String, title: String, detail: String)
    private var state: TournamentState { model.state }

    private func name(_ round: Int) -> String { BracketBuilder.roundName(round, of: state.totalRounds) }

    private var isInTournament: Bool {
        state.matches.contains { model.uid != nil && ($0.playerAId == model.uid || $0.playerBId == model.uid) }
    }

    private var content: Content {
        if model.isCancelled {
            return ("xmark.circle", "Tournament cancelled", "The host cancelled this event.")
        }
        switch state.phase {
        case .upcoming:
            return ("calendar", "Starts in \(Countdown.text(to: state.roundStart, from: model.now))",
                    isInTournament ? "Stay here. Miss the first minute and you lose."
                                   : model.tournament.scheduleText)
        case .notEnoughPlayers:
            return ("person.slash", "Not enough players", "It needed 2 players.")
        case .rest(let next):
            let start = Countdown.text(to: state.roundStart, from: model.now)
            if state.isOut(model.uid) { return ("flag.checkered", "You're out", "\(name(next)) starts in \(start).") }
            return ("hourglass", "\(name(next)) starts in \(start)",
                    isInTournament ? "You're through! Stay here." : "Next round soon.")
        case .playing(let round):
            return playing(round)
        case .finished:
            guard let champion = BracketBuilder.champion(state.matches) else {
                return ("person.slash", "No champion", "Nobody came to the final.")
            }
            let isMe = state.matches.first { $0.round == state.totalRounds }?.winnerId == model.uid && model.uid != nil
            return ("crown.fill", isMe ? "You're the champion!" : "Champion: \(champion)",
                    "\(model.tournament.rewardBadge) badge + \(model.tournament.rewardXP) XP")
        }
    }

    private func playing(_ round: Int) -> Content {
        let open = state.matches.filter { $0.round == round && $0.isReady && !$0.isDecided }.count
        let left = "\(open) \(open == 1 ? "match" : "matches") still playing. Ends in \(Countdown.text(to: state.roundEnd, from: model.now)) or sooner."
        if let match = model.myMatch {
            let opponent = (match.playerAId == model.uid ? match.playerB : match.playerA) ?? "your opponent"
            guard let play = model.play, play.round == round else { return ("play.circle", "Opening your match…", "Against \(opponent)") }
            guard play.finishedAt != nil else { return ("play.circle", "Loading…", "Against \(opponent)") }
            return ("hourglass", "\(play.correct) of \(play.questionCount) right",
                    "\(opponent) is at \(model.opponentPlay?.results.count ?? 0) of \(play.questionCount).")
        }
        if state.isOut(model.uid) { return ("flag.checkered", "You're out", "Good game. " + left) }
        if isInTournament { return ("checkmark.circle", "You're through!", left) }
        return ("dot.radiowaves.left.and.right", "\(name(round)) is live", left)
    }
}

#Preview("Status · light") {
    @Previewable @State var model = TournamentLiveModel(tournament: SeedData.tournaments[0], uid: "alex")
    ScrollView {
        TournamentStatusCard(model: model).padding(MASpacing.page)
        LiveBracket(model: model)
    }
    .maScreenBackground()
    .task { await model.listen() }
    .preferredColorScheme(.light)
}
