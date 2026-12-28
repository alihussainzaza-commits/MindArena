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
            RoomScreen(navigationTitle: model.tournament.name) {
                if let question = model.question, let play = model.play {
                    header(play)
                    questionCard(question)
                    answers(question)
                    VStack(alignment: .leading, spacing: MASpacing.lg) { feedback(question) }
                        .id(AnswerMoments.feedbackID)
                }
            }
            .modifier(AnswerMoments(phase: model.phase, selected: model.selected,
                                    correctIndex: model.question?.correctIndex, scroll: proxy))
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Give up") { isLeaving = true }
            }
        }
        .confirmationDialog("Give up this match?", isPresented: $isLeaving, titleVisibility: .visible) {
            Button("Give up", role: .destructive) { model.leaveMatch() }
        } message: {
            Text("Your opponent goes through and you're out of the tournament.")
        }
    }

    @ViewBuilder
    private func header(_ play: TournamentPlay) -> some View {
        ScreenHeader(contextLabel: BracketBuilder.roundName(play.round, of: model.state.totalRounds),
                     title: "Question \(model.index + 1) of \(model.questions.count)")
            .id(AnswerMoments.topID)

        AdaptiveStack {
            MetricTile(value: model.phase == .choosing ? "\(model.timeLeft)s" : "–", label: "Time left", icon: "clock")
            MetricTile(value: play.points.formatted(), label: "Your score", icon: "star")
            MetricTile(value: (model.opponentPlay?.points ?? 0).formatted(), label: opponentName, icon: "person")
        }
        if !play.results.isEmpty { AnswerDots(results: play.results) }
    }

    private var opponentName: String {
        model.snapshot.registrations.first { $0.id == model.play?.opponentId }?.name ?? "Opponent"
    }

    private func questionCard(_ question: LiveQuestion) -> some View {
        CardView {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Text(question.text)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.ma.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let media = question.media {
                    QuestionMediaView(media: media, showsDetails: false)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func answers(_ question: LiveQuestion) -> some View {
        VStack(spacing: MASpacing.sm) {
            ForEach(question.options.indices, id: \.self) { choice in
                AnswerOptionButton(letter: LiveQuestion.letters[choice], text: question.options[choice],
                                   state: state(of: choice, in: question)) {
                    model.select(choice)
                }
            }
        }
    }

    @ViewBuilder
    private func feedback(_ question: LiveQuestion) -> some View {
        switch model.phase {
        case .choosing:
            PrimaryButton("Submit answer", icon: "checkmark", isEnabled: model.selected != nil) { model.submit() }
        case .locked(let choice, let points):
            AnswerFeedbackCard(outcome: choice == question.correctIndex ? .correct(points: points) : .wrong,
                               question: question) { nextNote }
        case .timedOut:
            AnswerFeedbackCard(outcome: .timedOut(message: "No answer was sent, so this one scores 0."),
                               question: question) { nextNote }
        }
    }

    private var nextNote: some View {
        Text(model.play?.finishedAt == nil ? "The next question starts by itself." : "That was the last question.")
            .font(MAFont.caption)
            .foregroundStyle(Color.ma.textMuted)
    }

    private func state(of choice: Int, in question: LiveQuestion) -> AnswerOptionButton.OptionState {
        switch model.phase {
        case .choosing:
            return model.selected == choice ? .selected : .idle
        case .locked(let picked, _):
            if choice == question.correctIndex { return .correct }
            return choice == picked ? .wrong : .locked
        case .timedOut:
            return choice == question.correctIndex ? .correct : .locked
        }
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
                InfoNote(text: "No XP for you and your opponent. You two had several matches in the last 24 hours where one of you gave the win away.",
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
                    isInTournament ? "Stay on this page and your first match opens by itself. If you aren't here in the first minute, you lose the match."
                                   : "It starts by itself at \(model.tournament.scheduleText).")
        case .notEnoughPlayers:
            return ("person.slash", "Not enough players", "Fewer than 2 players registered, so it didn't start.")
        case .rest(let next):
            let start = Countdown.text(to: state.roundStart, from: model.now)
            if state.isOut(model.uid) { return ("flag.checkered", "You're out", "\(name(next)) starts in \(start). You can keep watching.") }
            return ("hourglass", "\(name(next)) starts in \(start)",
                    isInTournament ? "You're through! Stay here, your next match opens by itself." : "The next round starts by itself.")
        case .playing(let round):
            return playing(round)
        case .finished:
            guard let champion = BracketBuilder.champion(state.matches) else {
                return ("person.slash", "No champion", "Nobody was there for the final.")
            }
            let isMe = state.matches.first { $0.round == state.totalRounds }?.winnerId == model.uid && model.uid != nil
            return ("crown.fill", isMe ? "You're the champion!" : "Champion: \(champion)",
                    "\(model.tournament.rewardBadge) badge + \(model.tournament.rewardXP) XP")
        }
    }

    private func playing(_ round: Int) -> Content {
        let open = state.matches.filter { $0.round == round && $0.isReady && !$0.isDecided }.count
        let left = "\(open) \(open == 1 ? "match" : "matches") still playing. The round ends in \(Countdown.text(to: state.roundEnd, from: model.now)) at the latest."
        if let match = model.myMatch {
            let opponent = (match.playerAId == model.uid ? match.playerB : match.playerA) ?? "your opponent"
            guard let play = model.play, play.round == round else { return ("play.circle", "Opening your match…", "You play against \(opponent).") }
            guard play.finishedAt != nil else { return ("play.circle", "Loading the questions…", "You play against \(opponent).") }
            return ("hourglass", "You're done: \(play.correct) of \(play.questionCount) right",
                    "Waiting for \(opponent), who has answered \(model.opponentPlay?.results.count ?? 0) of \(play.questionCount). Watch the other matches below.")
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
