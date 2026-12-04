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
            ScreenHeader(contextLabel: "Player · \(model.room.name)",
                         title: "Connection interrupted",
                         subtitle: "Your connection dropped. We're trying to reconnect to room \(model.room.code.isEmpty ? model.room.name : model.room.code).")

            CardView {
                VStack(alignment: .leading, spacing: MASpacing.md) {
                    HStack(spacing: MASpacing.md) {
                        Image(systemName: "wifi.slash")
                            .font(.title)
                            .foregroundStyle(Color.ma.textWarning)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.isReconnecting ? "Reconnecting…" : "Waiting to reconnect")
                                .font(MAFont.section)
                                .foregroundStyle(Color.ma.textPrimary)
                            Text("Attempt \(attempt) of \(TimedQuestionViewModel.maxAttempts)")
                                .font(MAFont.caption)
                                .foregroundStyle(Color.ma.textMuted)
                        }
                        Spacer()
                        if model.isReconnecting { ProgressView() }
                    }
                    Text("Your spot is reserved for \(model.reserveSecondsLeft) more seconds. The live game continues while you're away.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textPrimary)
                        .contentTransition(.numericText())
                    ProgressBarView(value: Double(model.reserveSecondsLeft) / Double(TimedQuestionViewModel.reserveSeconds))
                }
            }
            .accessibilityElement(children: .combine)

            HStack(spacing: MASpacing.md) {
                MetricTile(value: "\(model.index + 1)/\(max(model.questions.count, 1))", label: "Last question", icon: "number")
                MetricTile(value: model.score.formatted(), label: "Saved score", icon: "star")
            }

            InfoNote(text: "When you return, you'll join the current question. Missed questions receive 0 points; saved answers stay safe.",
                     icon: "arrow.uturn.backward")

            VStack(spacing: MASpacing.sm) {
                PrimaryButton(model.isReconnecting ? "Reconnecting…" : "Try reconnecting now",
                              icon: "arrow.clockwise", isEnabled: !model.isReconnecting) {
                    Task { await model.tryReconnectNow() }
                }
                SecondaryButton("Leave game", icon: "rectangle.portrait.and.arrow.forward", action: onLeave)
                Text("Check Wi-Fi or mobile data, then try again.")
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
            ScreenHeader(contextLabel: "Player · \(model.room.name)", title: "You're back in")

            CardView(fill: Color.ma.bgSelected) {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Label("Connection restored", systemImage: "wifi")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.correct)
                    Text("You rejoined within 45 seconds. Your previous answers and score (\(model.score.formatted()) points) are preserved.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textPrimary)
                }
            }
            .accessibilityElement(children: .combine)

            InfoNote(text: "You'll return to the current question. Missed questions receive 0 points.", icon: "info.circle")

            PrimaryButton("Continue the current question", icon: "play.fill") {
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
            ScreenHeader(contextLabel: "Player · Connection", title: "Your seat has expired",
                         subtitle: "The game continued without you")

            CardView {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Label("Saved score: \(score.formatted()) points", systemImage: "star.fill")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                    Text("Your place was reserved for 45 seconds. You are now marked as left, but your earned points remain in the room standings.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            .accessibilityElement(children: .combine)

            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Find another room", icon: "magnifyingglass", action: onLeave)
                SecondaryButton("View your match history", icon: "clock.arrow.circlepath", action: onLeave)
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
