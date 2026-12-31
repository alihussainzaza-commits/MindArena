//
//  BotMatchView.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import SwiftUI

// Screens pushed inside the bot match.
enum BotFlowRoute: Hashable {
    case results
    case review
    case history
}

// The bot match shown full screen: questions → results → review or history.
struct BotFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session
    @State private var model: BotMatchViewModel
    @State private var path: [BotFlowRoute] = []
    @State private var isLeaving = false

    private let setup: BotSetup

    // Not while loading, on an error or after the match.
    private var isPlaying: Bool { model.result == nil && model.question != nil }

    init(setup: BotSetup) {
        self.setup = setup
        _model = State(initialValue: BotMatchViewModel(setup: setup))
    }

    // The answer review screen expects a room, so the practice set is described as one.
    static let practiceRoom = GameRoom(id: "bot-practice", code: "", name: "Atlas practice",
                                       hostName: "Atlas", quizTitle: "Atlas practice", category: .reasoning,
                                       questionCount: 10, timerSeconds: 20, maxPlayers: 2)

    var body: some View {
        NavigationStack(path: $path) {
            BotMatchView(model: model)
                // A new match starts the screen and its timer again.
                .id(ObjectIdentifier(model))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        // Asks first while the match is running.
                        Button("Leave") { if isPlaying { isLeaving = true } else { dismiss() } }
                    }
                }
                .leaveGameSheet(isPresented: $isLeaving, isActive: isPlaying, title: "Leave the match?",
                                message: "This match won't be saved.") { dismiss() }
                .navigationDestination(for: BotFlowRoute.self) { route in
                    switch route {
                    case .results:
                        if let result = model.result {
                            BotResultsView(result: result, saveState: model.saveState, newBadge: model.newBadge,
                                           onRetrySave: { Task { await model.save() } },
                                           path: $path, onPlayAgain: playAgain, onDone: { dismiss() })
                        }
                    case .review:
                        AnswerReviewView(model: MatchResultsViewModel(room: Self.practiceRoom, review: model.review))
                    case .history:
                        BotHistoryView()
                    }
                }
        }
        .onChange(of: model.result) { _, result in
            guard result != nil else { return }
            SoundPlayer.shared.play(.finished)
            path = [.results]
        }
        .onChange(of: model.saveState) { _, state in
            // The service saved the xp, this moves the level card straight away.
            if state == .saved, let result = model.result { session.addXP(result.xpEarned) }
        }
    }

    // The same category and difficulty with new questions.
    private func playAgain() {
        model = BotMatchViewModel(setup: setup)
        path = []
    }
}

struct BotMatchView: View {
    let model: BotMatchViewModel
    @Environment(SessionStore.self) private var session

    // Atlas is orange, so a player who didn't pick a colour is blue here.
    private var playerColor: Color {
        guard let user = session.currentUser, user.has(.sharpThinker), let chosen = user.prefs.avatarColor else { return Color.ma.reasoning }
        return chosen.color
    }

    private var playerName: String {
        let full = session.currentUser?.displayName ?? SeedData.player.displayName
        return full.split(separator: " ").first.map(String.init) ?? full
    }

    var body: some View {
        ScrollViewReader { proxy in
            matchContent
                .modifier(AnswerMoments(phase: model.phase, selected: model.selected,
                                        correctIndex: model.question?.correctIndex, scroll: proxy))
        }
    }

    private var matchContent: some View {
        RoomScreen(navigationTitle: "Atlas", spacing: MASpacing.lg) {
            VersusHeader(playerName: playerName, playerColor: playerColor, model: model)
                .id(AnswerMoments.topID)

            InfoNote(text: "\(model.level.title). 3 right: harder. 2 wrong: easier.", icon: "slider.horizontal.3")

            if let question = model.question {
                QuestionCard(question: question, label: "Question \(model.index + 1) of \(model.totalQuestions) · \(categoryName)")

                AnswerGrid(question: question,
                           state: { model.phase.state(of: $0, selected: model.selected, correct: question.correctIndex) },
                           onSelect: { model.select($0) })

                VStack(alignment: .leading, spacing: MASpacing.lg) { feedback(for: question) }
                    .id(AnswerMoments.feedbackID)
            } else if model.isLoading {
                LoadingView()
            } else {
                EmptyStateView(icon: "questionmark.folder", title: "No \(categoryName) questions",
                               message: "Check your connection, or pick another category.")
                PrimaryButton("Try again", icon: "arrow.clockwise") { Task { await model.prepare() } }
            }
        }
        .navigationBarBackButtonHidden()
        .task { await model.run() }
    }

    private var categoryName: String {
        SeedData.categories.first { $0.token == model.setup.category }?.name ?? ""
    }

    @ViewBuilder
    private func feedback(for question: LiveQuestion) -> some View {
        switch model.phase {
        case .choosing:
            VStack(spacing: MASpacing.sm) {
                Text(model.atlasAnswered ? "Atlas answered!" : "Thinking…")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(model.atlasAnswered ? Color.ma.textWarning : Color.ma.textMuted)
                PrimaryButton("Submit", icon: "checkmark", isEnabled: model.selected != nil) {
                    model.submit()
                }
            }
        case .locked(let choice, let points):
            AnswerFeedbackCard(outcome: choice == question.correctIndex ? .correct(points: points) : .wrong,
                               question: question) { atlasPick }
            nextButton
        case .timedOut:
            AnswerFeedbackCard(outcome: .timedOut(message: "No answer, 0 points."),
                               question: question) { atlasPick }
            nextButton
        }
    }

    // Shows what Atlas chose once the question is over.
    @ViewBuilder
    private var atlasPick: some View {
        if let plan = model.atlasPlan, model.atlasAnswered {
            Text("Atlas picked \(LiveQuestion.letters[plan.choice]) in \(Int(plan.seconds.rounded()))s · \(plan.isCorrect ? "correct" : "wrong")")
                .font(MAFont.caption.weight(.semibold))
                .foregroundStyle(Color.ma.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var nextButton: some View {
        PrimaryButton(model.isLastQuestion ? "Results" : "Next", icon: "arrow.right") {
            Task { await model.nextQuestion() }
        }
    }
}

// The player and Atlas with their scores, and the timer between them.
private struct VersusHeader: View {
    let playerName: String
    let playerColor: Color
    let model: BotMatchViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            Text("\(playerName) vs. Atlas")
                .font(MAFont.pageTitle)
                .foregroundStyle(Color.ma.textPrimary)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: MASpacing.md) {
                side(score: model.playerScore, name: "You", alignment: .leading) {
                    PlayerBlob(color: playerColor, size: 50, height: 44, isOpen: true)
                }
                side(score: model.atlasScore, name: "Atlas", alignment: .trailing) {
                    AtlasView(mood: model.mood, size: 58)
                }
            }
            .overlay {
                RingTimer(secondsLeft: model.timeLeft, total: model.setup.timerSeconds, size: 92, isStopped: model.phase != .choosing)
                    .padding(5)
                    .background(Color.ma.bgSurface, in: Circle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .headerBlock()
    }

    private func side(score: Int, name: String, alignment: HorizontalAlignment, @ViewBuilder character: () -> some View) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            Text(score.formatted())
                .font(MAFont.stat)
                .monospacedDigit()
                .foregroundStyle(Color.ma.textPrimary)
                .contentTransition(.numericText())
                .motion(.spring(duration: 0.4), value: score)
            Text(name)
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
            Spacer(minLength: MASpacing.sm)
            character()
        }
        .padding(.horizontal, MASpacing.md)
        .padding(.top, MASpacing.md)
        .frame(maxWidth: .infinity, minHeight: 116, alignment: Alignment(horizontal: alignment, vertical: .top))
        .background(Color.ma.bgHighlight, in: RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

#Preview("Bot match · dark") {
    BotFlowView(setup: BotSetup())
        .environment(SessionStore())
        .preferredColorScheme(.dark)
}
