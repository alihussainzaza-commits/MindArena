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
    @State private var review = MatchResultsViewModel(room: BotFlowView.practiceRoom)

    init(setup: BotSetup) {
        _model = State(initialValue: BotMatchViewModel(setup: setup))
    }

    // The answer review screen expects a room, so the practice set is described as one.
    static let practiceRoom = GameRoom(id: "bot-practice", code: "", name: "Atlas practice",
                                       hostName: "Atlas", quizTitle: "Mind Sprint", category: .reasoning,
                                       questionCount: 10, timerSeconds: 20, maxPlayers: 2)

    var body: some View {
        NavigationStack(path: $path) {
            BotMatchView(model: model)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Leave practice") { dismiss() }
                    }
                }
                .navigationDestination(for: BotFlowRoute.self) { route in
                    switch route {
                    case .results:
                        if let result = model.result {
                            BotResultsView(result: result, setup: model.setup, path: $path) { dismiss() }
                        }
                    case .review:
                        AnswerReviewView(model: review)
                    case .history:
                        BotHistoryView()
                    }
                }
        }
        .onChange(of: model.result) { _, result in
            guard let result else { return }
            // The service saved the xp, this moves the level card straight away.
            session.addXP(result.xpEarned)
            path = [.results]
        }
        .task { await review.load() }
    }
}

struct BotMatchView: View {
    let model: BotMatchViewModel
    @Environment(SessionStore.self) private var session

    private var playerName: String {
        let full = session.currentUser?.displayName ?? SeedData.player.displayName
        return full.split(separator: " ").first.map(String.init) ?? full
    }

    var body: some View {
        RoomScreen(navigationTitle: "Atlas") {
            ScreenHeader(contextLabel: "Player · \(model.setup.setTitle) practice",
                         title: "\(playerName) vs. Atlas")

            HStack(spacing: MASpacing.sm) {
                MetricTile(value: model.playerScore.formatted(), label: "Your score", icon: "person")
                MetricTile(value: model.atlasScore.formatted(), label: "Atlas score", icon: "cpu")
                MetricTile(value: "\(model.timeLeft)s", label: "Time left", icon: "clock")
            }

            CardView(fill: Color.ma.bgSelected) {
                HStack(alignment: .top, spacing: MASpacing.md) {
                    AtlasView(mood: model.mood, size: 48)
                    VStack(alignment: .leading, spacing: MASpacing.xs) {
                        Text("Adaptive difficulty · \(model.level.title)")
                            .font(MAFont.rowTitle)
                            .foregroundStyle(Color.ma.textPrimary)
                        Text(model.adaptive.message)
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                    }
                }
            }
            .accessibilityElement(children: .combine)

            if let question = model.question {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Text("Question \(model.index + 1) of \(model.totalQuestions) · \(categoryName)")
                        .font(MAFont.contextLabel)
                        .textCase(.uppercase)
                        .foregroundStyle(Color.ma.textMuted)
                    Text(question.text)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.ma.textPrimary)
                }

                VStack(spacing: MASpacing.sm) {
                    ForEach(question.options.indices, id: \.self) { choice in
                        AnswerOptionButton(letter: LiveQuestion.letters[choice],
                                           text: question.options[choice],
                                           state: optionState(choice, question: question)) {
                            model.select(choice)
                        }
                    }
                }

                feedback(for: question)
            }

            Label("Practice mode · No impact on multiplayer rank", systemImage: "info.circle")
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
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
                Text(model.atlasAnswered ? "Atlas has answered. Can you beat its time?" : "Atlas is thinking…")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(model.atlasAnswered ? Color.ma.textWarning : Color.ma.textMuted)
                PrimaryButton("Submit answer", icon: "checkmark", isEnabled: model.selected != nil) {
                    model.submit()
                }
            }
        case .locked(let choice, let points):
            let isCorrect = choice == question.correctIndex
            CardView(fill: Color.ma.bgSurface) {
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Label(isCorrect ? "Correct! +\(points) points" : "Not quite · Correct answer: \(question.correctLetter)",
                          systemImage: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(MAFont.section)
                        .foregroundStyle(isCorrect ? Color.ma.correct : Color.ma.wrong)
                    Text("Why this is right: \(question.explanation)")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textPrimary)
                    atlasPick
                }
            }
            .accessibilityElement(children: .combine)
            nextButton
        case .timedOut:
            CardView(fill: Color.ma.bgSurface) {
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Label("Time's up · Correct answer: \(question.correctLetter)", systemImage: "clock.badge.xmark")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textWarning)
                    atlasPick
                }
            }
            .accessibilityElement(children: .combine)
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
        }
    }

    private var nextButton: some View {
        PrimaryButton(model.isLastQuestion ? "Continue to match summary" : "Next question", icon: "arrow.right") {
            Task { await model.nextQuestion() }
        }
    }

    private func optionState(_ choice: Int, question: LiveQuestion) -> AnswerOptionButton.OptionState {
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

#Preview("Bot match · dark") {
    BotFlowView(setup: BotSetup())
        .environment(SessionStore())
        .preferredColorScheme(.dark)
}
