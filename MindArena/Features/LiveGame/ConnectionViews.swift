//
//  ConnectionViews.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import SwiftUI

// Shown while the player is offline. Their spot is held for 45 seconds.
struct ConnectionLostView: View {
    let model: TimedQuestionViewModel
    let attempt: Int
    let onLeave: () -> Void

    var body: some View {
        RoomScreen(navigationTitle: "Reconnecting") {
            ScreenHeader(title: "Connection lost") {
                AtlasActor(act: .offline, actID: 1, size: 120)
                    .frame(maxWidth: .infinity)
            }

            CardView {
                VStack(alignment: .leading, spacing: MASpacing.md) {
                    HStack(spacing: MASpacing.md) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.isReconnecting ? "Reconnecting…" : "Waiting…")
                                .font(MAFont.section)
                                .foregroundStyle(Color.ma.textPrimary)
                            Text("Try \(attempt) · every 10 seconds")
                                .font(MAFont.caption)
                                .foregroundStyle(Color.ma.textMuted)
                        }
                        Spacer()
                        if model.isReconnecting { ProgressView() }
                    }
                    Text("Your seat is saved for \(model.reserveSecondsLeft) seconds. The game goes on.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textPrimary)
                        .contentTransition(.numericText())
                    ProgressBarView(value: Double(model.reserveSecondsLeft) / Double(TimedQuestionViewModel.reserveSeconds))
                }
            }
            .accessibilityElement(children: .combine)

            AdaptiveStack {
                MetricTile(value: "\(model.index + 1)/\(max(model.questions.count, 1))", label: "Last question", icon: "number")
                MetricTile(value: model.score.formatted(), label: "Saved score", icon: "star")
            }

            InfoNote(text: "Missed questions score 0. Your answers are saved.",
                     icon: "arrow.uturn.backward")

            VStack(spacing: MASpacing.sm) {
                PrimaryButton(model.isReconnecting ? "Reconnecting…" : "Try now",
                              icon: "arrow.clockwise", isEnabled: !model.isReconnecting) {
                    Task { await model.tryReconnectNow() }
                }
                SecondaryButton("Leave game", icon: "rectangle.portrait.and.arrow.forward", action: onLeave)
                Text("Check Wi-Fi or mobile data.")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

// Shown when the player made it back within 45 seconds.
struct RejoinedView: View {
    let model: TimedQuestionViewModel

    var body: some View {
        RoomScreen(navigationTitle: "Back in") {
            ScreenHeader(title: "You're back!") {
                AtlasActor(act: .online, actID: 1, size: 120)
                    .frame(maxWidth: .infinity)
            }

            CardView(fill: Color.ma.bgSelected) {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Label("Connection restored", systemImage: "wifi")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textCorrect)
                    Text("Your \(model.score.formatted()) points are saved.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textPrimary)
                }
            }
            .accessibilityElement(children: .combine)

            InfoNote(text: "Missed questions score 0.", icon: "info.circle")

            PrimaryButton("Continue", icon: "play.fill") {
                model.continueAfterRejoin()
            }
        }
    }
}

// Shown when the 45 seconds ran out. The player is marked as left but keeps their points.
struct ReconnectTimeoutView: View {
    let score: Int
    let onLeave: () -> Void

    var body: some View {
        RoomScreen(navigationTitle: "Seat expired") {
            ScreenHeader(title: "You lost your seat")

            CardView {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Label("Saved score: \(score.formatted()) points", systemImage: "star.fill")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                    Text("You were away for over 45 seconds. Your points still count.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            .accessibilityElement(children: .combine)

            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Find a game", icon: "magnifyingglass", action: onLeave)
                SecondaryButton("History", icon: "clock.arrow.circlepath", action: onLeave)
            }
        }
    }
}

#Preview("Connection lost · dark") {
    NavigationStack {
        ConnectionLostView(model: TimedQuestionViewModel(room: SeedData.rooms[0]), attempt: 2, onLeave: {})
    }
    .preferredColorScheme(.dark)
}

#Preview("Seat expired · light") {
    NavigationStack {
        ReconnectTimeoutView(score: 420, onLeave: {})
    }
    .preferredColorScheme(.light)
}
