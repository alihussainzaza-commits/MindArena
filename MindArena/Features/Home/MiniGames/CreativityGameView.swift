//
//  CreativityGameView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 15/12/2026.
//

import SwiftUI

// Shows a prompt and three boxes for ideas, with a timer on harder levels.
struct CreativityGameView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var model: CreativityGameViewModel

    init(difficulty: Difficulty, service: MiniGameServiceProtocol? = nil) {
        _model = State(initialValue: CreativityGameViewModel(difficulty: difficulty, service: service))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                if let result = model.result {
                    MiniGameResultView(result: result,
                                       detail: "\(result.correct) of \(result.total) ideas",
                                       onPlayAgain: { model.restart() },
                                       onDone: { dismiss() })
                } else {
                    game
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.top, MASpacing.xs)
            .padding(.bottom, MASpacing.xl)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .maScreenBackground()
        .screenTitle("Creativity")
        // The back button asks first while a game is running.
        .asksBeforeGoingBack(isActive: model.result == nil, title: "Leave the game?",
                             message: "This game won't be saved.")
        // Runs again on play again so the timer starts over.
        .task(id: model.round) { await model.runTimer() }
        .onChange(of: model.result) { _, result in
            if let result { session.addXP(result.xp) }
        }
    }

    private var game: some View {
        @Bindable var model = model
        return VStack(alignment: .leading, spacing: MASpacing.lg) {
            ScreenHeader(title: "Three quick ideas",
                         subtitle: "At least two words each.")

            CardView {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Label("Prompt", systemImage: "lightbulb")
                        .font(MAFont.contextLabel)
                        .foregroundStyle(Color.ma.textMuted)
                    Text(model.prompt)
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let left = model.secondsLeft {
                Label("\(left)s left", systemImage: "clock")
                    .font(MAFont.rowTitle.monospacedDigit())
                    .foregroundStyle(left <= 10 ? Color.ma.textWarning : Color.ma.textMuted)
                    .accessibilityLabel("\(left) seconds left")
            }

            ForEach(model.ideas.indices, id: \.self) { index in
                MATextField(title: "Idea \(index + 1)", text: $model.ideas[index],
                            placeholder: "Type an idea", icon: "pencil")
            }

            Text("\(model.validCount) of \(CreativityGameViewModel.ideaCount) ready")
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)

            PrimaryButton("Submit", icon: "paperplane", isEnabled: model.canSubmit) {
                Task { await model.submit() }
            }
        }
    }
}

#Preview("Hard") {
    NavigationStack {
        CreativityGameView(difficulty: .hard, service: MockMiniGameService())
    }
    .environment(SessionStore())
    .preferredColorScheme(.dark)
}

#Preview("Easy · light") {
    NavigationStack {
        CreativityGameView(difficulty: .easy, service: MockMiniGameService())
    }
    .environment(SessionStore())
    .preferredColorScheme(.light)
}
